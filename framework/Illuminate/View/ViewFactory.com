$!
$! ViewFactory.com - Find, compile and render Blade views.
$!
$! Usage:  VIEW name [/STATUS=n]            the "view" helper: render a view
$!                                          as the response
$!
$!      $       view welcome
$!      $       view users.show
$!
$! A view name maps to a template on the LARAVEL$VIEWS search list:
$! "users.show" is LARAVEL$VIEWS:[USERS]SHOW.BLADE.  Templates are compiled
$! (BladeCompiler.com) into command procedures kept in
$! LARAVEL$APP:[STORAGE.FRAMEWORK.VIEWS] and recompiled when the template
$! is newer.  The compiled view runs as an inner procedure level, so every
$! local symbol of the controller (or route closure) is visible to it:
$! that is how data reaches the view.
$!
$! Actions used by compiled views (and by ABORT):
$!      RENDER name             render into the current output channel
$!      COMPILE name            compile now; the result is in LV_VIEW_COMPILED
$!      SECTION_START name      send output to a new section until
$!      SECTION_STOP            ...the section ends
$!      SECTION_SET name        a one-line section: @section('title', 'Home')
$!      YIELD name              write a section's content
$!      YIELD_INLINE out name   a section's content as a string
$! SECTION_SET's text and YIELD's default come in the global LV_VIEW_ARG,
$! so that any characters survive (no re-quoting of parameters).
$!      CLEANUP                 delete the section scratch files
$!      CLEAR                   delete every compiled view (VIEW:CLEAR)
$!
$! Locals use the LV_VF_ prefix so they never hide the caller's symbols.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       lv_vf_actions = "/RENDER/COMPILE/SECTION_START/SECTION_STOP/" + -
                        "SECTION_SET/YIELD/YIELD_INLINE/CLEANUP/CLEAR/"
$       lv_vf_action = f$edit(p1, "UPCASE,TRIM")
$       if lv_vf_action .nes. "" .and. -
           f$locate("/" + lv_vf_action + "/", lv_vf_actions) .lt. -
           f$length(lv_vf_actions)
$       then
$           gosub 'lv_vf_action'
$           goto exit
$       endif
$!
$! The "view" helper: P1 is the view name, optionally /STATUS=n.
$!
$       lv_vf_name = p1
$       lv_vf_status = 200
$       if f$edit(f$extract(0, 8, p2), "UPCASE") .eqs. "/STATUS="
$       then
$           lv_vf_status = f$integer(f$extract(8, 3, p2))
$       endif
$       response reset
$       lv_resp_status == lv_vf_status
$       lv_resp_type == "text/html; charset=UTF-8"
$       gosub render
$       lv_resp_ready == 1
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! RENDER: compile if needed, then run the compiled view.
$! -------------------------------------------------------------------------
$RENDER:
$       if lv_vf_action .eqs. "RENDER"
$       then
$           lv_vf_name = p2
$       endif
$       gosub compile
$       if .not. status
$       then
$           return
$       endif
$       @'lv_view_compiled'
$       return
$!
$! -------------------------------------------------------------------------
$! COMPILE: locate the template; recompile when it is newer.
$! -------------------------------------------------------------------------
$COMPILE:
$       if lv_vf_action .eqs. "COMPILE"
$       then
$           lv_vf_name = p2
$       endif
$       lv_vf_name = f$edit(lv_vf_name, "LOWERCASE,COLLAPSE")
$       lv_vf_dir = ""
$       lv_vf_base = lv_vf_name
$       lv_vf_i = 0
$path_loop:
$       lv_vf_part = f$element(lv_vf_i, ".", lv_vf_name)
$       lv_vf_next = f$element(lv_vf_i + 1, ".", lv_vf_name)
$       if lv_vf_next .eqs. "."
$       then
$           lv_vf_base = lv_vf_part
$           goto end_path_loop
$       endif
$       if lv_vf_dir .nes. ""
$       then
$           lv_vf_dir = lv_vf_dir + "."
$       endif
$       lv_vf_dir = lv_vf_dir + lv_vf_part
$       lv_vf_i = lv_vf_i + 1
$       goto path_loop
$end_path_loop:
$       if lv_vf_dir .eqs. ""
$       then
$           lv_vf_dir = "000000"
$       endif
$       lv_vf_spec = "LARAVEL$VIEWS:[" + lv_vf_dir + "]" + lv_vf_base + ".BLADE"
$       file exists lv_view_found 'lv_vf_spec'
$       lv_vf_source = lv_view_found
$       if lv_vf_source .eqs. ""
$       then
$           write sys$error "%LARAVEL-E-NOVIEW, view not found: ", lv_vf_name
$           status = %X10000002
$           return
$       endif
$       lv_vf_compiled_name = lv_vf_name
$dot_loop:
$       lv_vf_dot = f$locate(".", lv_vf_compiled_name)
$       if lv_vf_dot .lt. f$length(lv_vf_compiled_name)
$       then
$           lv_vf_compiled_name[lv_vf_dot, 1] := "$"
$           goto dot_loop
$       endif
$       lv_view_compiled == "LARAVEL$APP:[STORAGE.FRAMEWORK.VIEWS]" + -
                            lv_vf_compiled_name + ".COM"
$       file exists lv_view_found 'lv_view_compiled'
$       lv_vf_existing = lv_view_found
$       if lv_vf_existing .nes. ""
$       then
$           lv_vf_source_time = f$cvtime(f$file_attributes(lv_vf_source, -
                                         "RDT"), "COMPARISON")
$           lv_vf_compiled_time = f$cvtime(f$file_attributes(lv_vf_existing, -
                                           "RDT"), "COMPARISON")
$           if lv_vf_compiled_time .gts. lv_vf_source_time
$           then
$               return
$           endif
$       endif
$       @laravel$illuminate:BladeCompiler 'lv_vf_source' 'lv_view_compiled'
$       status = $status
$       return
$!
$! -------------------------------------------------------------------------
$! Sections and layouts.
$! -------------------------------------------------------------------------
$!
$! Sections are captured in scratch files.  LV_VIEW_SECTION_name holds the
$! file (or, for SECTION_SET, the text) and LV_VIEW_SECTION_name_KIND says
$! which.  LV_VIEW_STACK remembers the outer output channels.
$!
$SECTION_START:
$       if f$type(lv_view_depth) .eqs. ""
$       then
$           lv_view_depth == 0
$           lv_view_stack == ""
$           lv_view_files == ""
$       endif
$       lv_vf_section = f$edit(p2, "UPCASE,COLLAPSE")
$       lv_view_depth == lv_view_depth + 1
$       lv_vf_channel = "LV_SECTION_" + f$string(lv_view_depth)
$       lv_vf_file = "LARAVEL$APP:[STORAGE.FRAMEWORK.CACHE]SECTION_" + -
                     f$unique() + ".TMP"
$       open/write 'lv_vf_channel' 'lv_vf_file'
$       lv_view_stack == lv_out + "," + lv_view_stack
$       lv_view_files == lv_view_files + lv_vf_file + ","
$       lv_out == lv_vf_channel
$!
$!      A child view's section is defined before its layout yields it, so
$!      the first definition wins (as in Blade).
$!
$       if f$type(lv_view_section_'lv_vf_section') .eqs. ""
$       then
$           lv_view_section_'lv_vf_section' == lv_vf_file
$           lv_view_section_'lv_vf_section'_kind == "FILE"
$           gosub remember_section
$       endif
$       return
$!
$SECTION_STOP:
$       close 'lv_out'
$       lv_out == f$element(0, ",", lv_view_stack)
$       lv_view_stack == lv_view_stack - (lv_out + ",")
$       lv_view_depth == lv_view_depth - 1
$       return
$!
$SECTION_SET:
$       lv_vf_section = f$edit(p2, "UPCASE,COLLAPSE")
$       if f$type(lv_view_section_'lv_vf_section') .eqs. ""
$       then
$           lv_view_section_'lv_vf_section' == lv_view_arg
$           lv_view_section_'lv_vf_section'_kind == "TEXT"
$           gosub remember_section
$       endif
$       return
$!
$! Remember a section name so CLEANUP can forget it after the request.
$!
$remember_section:
$       if f$type(lv_view_sections) .eqs. ""
$       then
$           lv_view_sections == ""
$       endif
$       lv_view_sections == lv_view_sections + lv_vf_section + ","
$       return
$!
$YIELD:
$       lv_vf_section = f$edit(p2, "UPCASE,COLLAPSE")
$       if f$type(lv_view_section_'lv_vf_section') .eqs. ""
$       then
$           if lv_view_arg .nes. ""
$           then
$               write 'lv_out' lv_view_arg
$           endif
$           return
$       endif
$       lv_vf_value = lv_view_section_'lv_vf_section'
$       if lv_view_section_'lv_vf_section'_kind .eqs. "TEXT"
$       then
$           write 'lv_out' lv_vf_value
$           return
$       endif
$       open/read lv_vf_in 'lv_vf_value'
$yield_loop:
$       read/end_of_file=end_yield_loop lv_vf_in lv_vf_line
$       write 'lv_out' lv_vf_line
$       goto yield_loop
$end_yield_loop:
$       close lv_vf_in
$       return
$!
$YIELD_INLINE:
$       lv_vf_out = p2
$       lv_vf_section = f$edit(p3, "UPCASE,COLLAPSE")
$       lv_vf_text = lv_view_arg
$       if f$type(lv_view_section_'lv_vf_section') .eqs. ""
$       then
$           'lv_vf_out' == lv_vf_text
$           return
$       endif
$       lv_vf_value = lv_view_section_'lv_vf_section'
$       if lv_view_section_'lv_vf_section'_kind .eqs. "TEXT"
$       then
$           'lv_vf_out' == lv_vf_value
$           return
$       endif
$       lv_vf_text = ""
$       open/read lv_vf_in 'lv_vf_value'
$inline_loop:
$       read/end_of_file=end_inline_loop lv_vf_in lv_vf_line
$       lv_vf_text = lv_vf_text + f$edit(lv_vf_line, "TRIM")
$       goto inline_loop
$end_inline_loop:
$       close lv_vf_in
$       'lv_vf_out' == lv_vf_text
$       return
$!
$CLEANUP:
$       if f$type(lv_view_sections) .eqs. ""
$       then
$           lv_view_sections == ""
$       endif
$       lv_vf_i = 0
$forget_loop:
$       lv_vf_section = f$element(lv_vf_i, ",", lv_view_sections)
$       lv_vf_i = lv_vf_i + 1
$       if lv_vf_section .eqs. "," .or. lv_vf_section .eqs. ""
$       then
$           goto end_forget_loop
$       endif
$       if f$type(lv_view_section_'lv_vf_section') .nes. ""
$       then
$           delete/symbol/global lv_view_section_'lv_vf_section'
$           delete/symbol/global lv_view_section_'lv_vf_section'_kind
$       endif
$       goto forget_loop
$end_forget_loop:
$       lv_view_sections == ""
$       if f$type(lv_view_files) .eqs. ""
$       then
$           return
$       endif
$       lv_vf_i = 0
$cleanup_loop:
$       lv_vf_file = f$element(lv_vf_i, ",", lv_view_files)
$       lv_vf_i = lv_vf_i + 1
$       if lv_vf_file .eqs. "," .or. lv_vf_file .eqs. ""
$       then
$           goto end_cleanup_loop
$       endif
$       file delete 'lv_vf_file'
$       goto cleanup_loop
$end_cleanup_loop:
$       lv_view_files == ""
$       return
$!
$CLEAR:
$       lv_vf_count = 0
$clear_loop:
$       lv_vf_file = f$search("LARAVEL$APP:[STORAGE.FRAMEWORK.VIEWS]*.COM;*")
$       if lv_vf_file .eqs. ""
$       then
$           goto end_clear_loop
$       endif
$       delete/nolog 'lv_vf_file'
$       lv_vf_count = lv_vf_count + 1
$       goto clear_loop
$end_clear_loop:
$       lv_view_cleared == lv_vf_count
$       return
$!
$!+
$! Description:   Locates, compiles and renders Blade templates.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
