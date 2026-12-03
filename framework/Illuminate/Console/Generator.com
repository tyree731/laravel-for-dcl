$!
$! Generator.com - Create a file from a stub (the make: commands).
$!
$! Usage:  @LARAVEL$ILLUMINATE:GENERATOR stub target kind
$!
$! Copies LARAVEL$FRAMEWORK:[STUBS]stub.STUB (or the application's own
$! LARAVEL$APP:[STUBS]stub.STUB, if present, as with "artisan stub:publish")
$! to the file target, replacing these placeholders, which the caller sets
$! as local symbols:
$!
$!      {{ class }}     LV_GEN_CLASS    e.g. UserController
$!      {{ name }}      LV_GEN_NAME     e.g. user_controller
$!      {{ table }}     LV_GEN_TABLE    e.g. users
$!      {{ date }}      today, DD-MMM-YYYY
$!      {{ author }}    the user name of the process
$!      {{ path }}      LV_GEN_PATH     e.g. app/Http/Controllers/UserController.com
$!
$! kind ("Controller") is only used in the messages.  An existing target
$! is never overwritten.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       lv_gn_stub = "LARAVEL$APP:[STUBS]" + p1 + ".STUB"
$       file exists lv_gn_found 'lv_gn_stub'
$       if lv_gn_found .eqs. ""
$       then
$           lv_gn_stub = "LARAVEL$FRAMEWORK:[STUBS]" + p1 + ".STUB"
$       endif
$       lv_gn_target = p2
$       lv_gn_kind = p3
$       lv_gn_shown = f$edit(lv_gn_target - "LARAVEL$APP:", "UPCASE")
$       if f$type(lv_gen_path) .nes. ""
$       then
$           lv_gn_shown = lv_gen_path
$       endif
$       file exists lv_gn_found 'lv_gn_target'
$       if lv_gn_found .nes. ""
$       then
$           component error "''lv_gn_kind' already exists."
$           status = %X10000002
$           goto exit
$       endif
$       lv_gn_date = f$cvtime(, "ABSOLUTE", "DATE")
$       lv_gen_author = f$edit(f$getjpi("", "USERNAME"), "TRIM")
$       lv_gn_names = "class,name,table,date,author,path"
$       open/read lv_gn_in 'lv_gn_stub'
$!
$!      Quoted, with the extended parse style, so that the name keeps its
$!      case on an ODS-5 disk (app/Http/Controllers/PostController.com, as
$!      Laravel names it).  The process's own style is put back at once.
$!
$       lv_gn_style = f$getjpi("", "PARSE_STYLE_PERM")
$       set noon
$       set process/parse_style=extended
$       set on
$       open/write lv_gn_out "''lv_gn_target'"
$       if lv_gn_style .nes. "" .and. lv_gn_style .nes. "EXTENDED"
$       then
$           set process/parse_style='lv_gn_style'
$       endif
$line_loop:
$       read/end_of_file=end_line_loop lv_gn_in lv_gn_line
$       lv_gn_i = 0
$placeholder_loop:
$       lv_gn_name = f$element(lv_gn_i, ",", lv_gn_names)
$       lv_gn_i = lv_gn_i + 1
$       if lv_gn_name .eqs. ","
$       then
$           write lv_gn_out lv_gn_line
$           goto line_loop
$       endif
$       if f$locate("{{ " + lv_gn_name + " }}", lv_gn_line) .ge. -
           f$length(lv_gn_line)
$       then
$           goto placeholder_loop
$       endif
$       lv_gn_with = ""
$       if f$type(lv_gen_'lv_gn_name') .nes. ""
$       then
$           lv_gn_with = lv_gen_'lv_gn_name'
$       endif
$       if lv_gn_name .eqs. "date"
$       then
$           lv_gn_with = lv_gn_date
$       endif
$       str replace lv_gn_replaced lv_gn_line "{{ ''lv_gn_name' }}" -
            "''lv_gn_with'"
$       lv_gn_line = lv_gn_replaced
$       goto placeholder_loop
$end_line_loop:
$       close lv_gn_in
$       close lv_gn_out
$       component info "''lv_gn_kind' [''lv_gn_shown'] created successfully."
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Stub-based file generator for the make: commands.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
