$!
$! BladeCompiler.com - Compile a Blade template into a command procedure.
$!
$! Usage:  @LARAVEL$ILLUMINATE:BladeCompiler source-file compiled-file
$!
$! Like Laravel, which compiles Blade to PHP, this compiles Blade to DCL.
$! Each template line becomes WRITE commands on the channel named by the
$! global symbol LV_OUT (the response body, or a section being captured).
$!
$! Echoes, anywhere in a line:
$!      {{ expr }}          value of a DCL expression, HTML-escaped
$!      {!! expr !!}        value of a DCL expression, unescaped
$!      {{-- note --}}      comment, removed (may span lines)
$!      @yield('name', 'default')       a section's text
$! "user.name" is shorthand for the symbol USER_NAME, and an undefined
$! symbol echoes as an empty string rather than an error.
$!
$! Directives, each alone on its line:
$!      @if (expr)  @elseif (expr)  @else  @endif
$!      @unless (expr)  @endunless
$!      @isset (symbol)  @endisset
$!      @foreach (item in list)  @endforeach
$!      @extends('layout')  @section('name')  @endsection
$!      @section('name', 'text')  @yield('name')  @include('view')
$!      @dcl ... @enddcl    raw DCL, copied as is (Blade's @php)
$!
$! @foreach walks a comma-separated list, or a model collection (records
$! separated by LV_RS, fields by LV_US, field names in <list>_FIELDS),
$! when it also sets item_<field> for every field ({{ user.name }}).
$! Inside the loop, loop.index, loop.iteration, loop.first and loop.last
$! work as in Blade.  Loop bodies are compiled into GOSUB subroutines
$! placed after the view's EXIT, so that no label sits inside an IF block.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       lv_bc_source = p1
$       lv_bc_target = p2
$       lv_bc_scratch = "LARAVEL$APP:[STORAGE.FRAMEWORK.CACHE]BLADE_" + -
                        f$unique()
$       lv_bc_indent = "$       "
$       lv_bc_loops = 0
$       lv_bc_stack = ""
$       lv_bc_if_depth = 0
$       lv_bc_extends = 0
$       lv_bc_sections = 0
$       lv_bc_in_comment = 0
$       lv_bc_in_dcl = 0
$       lv_bc_line_number = 0
$       open/read lv_bc_in 'lv_bc_source'
$       open/write lv_bc_main 'lv_bc_target'
$       lv_bc_out = "LV_BC_MAIN"
$       write lv_bc_main "$! Compiled from ", lv_bc_source
$       write lv_bc_main "$! by Laravel for DCL on ", f$time(), ".  Do not edit."
$       write lv_bc_main "$!"
$       write lv_bc_main lv_bc_indent, "lv_cv_extends = """""
$!
$! Compile line by line.
$!
$line_loop:
$       read/end_of_file=end_line_loop lv_bc_in lv_bc_line
$       lv_bc_line_number = lv_bc_line_number + 1
$       if lv_bc_in_dcl
$       then
$           gosub dcl_line
$           goto line_loop
$       endif
$       lv_bc_trimmed = f$edit(lv_bc_line, "TRIM")
$       if f$extract(0, 1, lv_bc_trimmed) .eqs. "@" .and. .not. lv_bc_in_comment
$       then
$           gosub directive
$           if lv_bc_handled
$           then
$               goto line_loop
$           endif
$       endif
$       gosub text_line
$       goto line_loop
$end_line_loop:
$       close lv_bc_in
$!
$! Render the layout, if any, then close the main body.
$!
$       write lv_bc_main lv_bc_indent, "if lv_cv_extends .nes. """""
$       write lv_bc_main lv_bc_indent, "then"
$       write lv_bc_main lv_bc_indent, "    @laravel$illuminate:ViewFactory ", -
            "render 'lv_cv_extends'"
$       write lv_bc_main lv_bc_indent, "endif"
$       write lv_bc_main lv_bc_indent, "exit 1"
$!
$! Append the loop subroutines.
$!
$       lv_bc_n = 0
$append_loop:
$       lv_bc_n = lv_bc_n + 1
$       if lv_bc_n .gt. lv_bc_loops
$       then
$           goto end_append_loop
$       endif
$       open/read lv_bc_part 'lv_bc_scratch'_'lv_bc_n'.TMP
$append_line_loop:
$       read/end_of_file=end_append_line_loop lv_bc_part lv_bc_line
$       write lv_bc_main lv_bc_line
$       goto append_line_loop
$end_append_line_loop:
$       close lv_bc_part
$       delete/nolog 'lv_bc_scratch'_'lv_bc_n'.TMP;*
$       goto append_loop
$end_append_loop:
$       close lv_bc_main
$       goto exit
$fail:
$       status = $status
$       write sys$error "%LARAVEL-E-BLADE, cannot compile ", lv_bc_source, -
            " (line ", lv_bc_line_number, ")"
$       if f$trnlnm("LV_BC_IN") .nes. ""
$       then
$           close lv_bc_in
$       endif
$       if f$trnlnm("LV_BC_MAIN") .nes. ""
$       then
$           close lv_bc_main
$           delete/nolog 'lv_bc_target';*
$       endif
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: write lv_bc_code (one DCL command, without the
$! leading "$" and indentation) to the current output.
$! -------------------------------------------------------------------------
$emit:
$       write 'lv_bc_out' lv_bc_indent, lv_bc_code
$       return
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: the text inside the outermost parentheses of
$! lv_bc_trimmed, in lv_bc_arg; and lv_bc_name, its first argument with
$! any quotes removed.
$! -------------------------------------------------------------------------
$directive_argument:
$       lv_bc_open = f$locate("(", lv_bc_trimmed)
$       lv_bc_close = f$length(lv_bc_trimmed) - 1
$close_loop:
$       if lv_bc_close .le. lv_bc_open .or. -
           f$extract(lv_bc_close, 1, lv_bc_trimmed) .eqs. ")"
$       then
$           goto end_close_loop
$       endif
$       lv_bc_close = lv_bc_close - 1
$       goto close_loop
$end_close_loop:
$       lv_bc_arg = ""
$       if lv_bc_close .gt. lv_bc_open
$       then
$           lv_bc_arg = f$edit(f$extract(lv_bc_open + 1, -
                               lv_bc_close - lv_bc_open - 1, lv_bc_trimmed), -
                               "TRIM")
$       endif
$       lv_bc_name = f$edit(f$element(0, ",", lv_bc_arg), "TRIM") - "'" - "'" -
                     - """" - """"
$       lv_bc_rest = ""
$       lv_bc_comma = f$locate(",", lv_bc_arg)
$       if lv_bc_comma .lt. f$length(lv_bc_arg)
$       then
$           lv_bc_rest = f$edit(f$extract(lv_bc_comma + 1, -
                                f$length(lv_bc_arg), lv_bc_arg), "TRIM")
$       endif
$       return
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: turn a Blade expression in lv_bc_expr into DCL.
$! A single-quoted string becomes a DCL string literal; "user.name"
$! becomes USER_NAME.  lv_bc_simple is true for a plain symbol name.
$! -------------------------------------------------------------------------
$expression:
$       lv_bc_expr = f$edit(lv_bc_expr, "TRIM")
$       lv_bc_simple = 0
$       lv_bc_first = f$extract(0, 1, lv_bc_expr)
$       lv_bc_last = f$extract(f$length(lv_bc_expr), 1, " " + lv_bc_expr)
$       if lv_bc_first .eqs. "'" .and. lv_bc_last .eqs. "'" .and. -
           f$length(lv_bc_expr) .ge. 2
$       then
$           lv_bc_text = f$extract(1, f$length(lv_bc_expr) - 2, lv_bc_expr)
$           str dcl_quote lv_bc_literal lv_bc_text
$           lv_bc_expr = lv_bc_literal
$           return
$       endif
$       lv_bc_valid = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_$."
$       lv_bc_upper = f$edit(lv_bc_expr, "UPCASE")
$       lv_bc_simple = lv_bc_expr .nes. "" .and. -
                       f$locate(f$extract(0, 1, lv_bc_upper), "0123456789.") -
                       .ge. 11
$       lv_bc_k = 0
$simple_loop:
$       if .not. lv_bc_simple .or. lv_bc_k .ge. f$length(lv_bc_upper)
$       then
$           goto end_simple_loop
$       endif
$       if f$locate(f$extract(lv_bc_k, 1, lv_bc_upper), lv_bc_valid) .ge. -
           f$length(lv_bc_valid)
$       then
$           lv_bc_simple = 0
$       endif
$       lv_bc_k = lv_bc_k + 1
$       goto simple_loop
$end_simple_loop:
$       if .not. lv_bc_simple
$       then
$           return
$       endif
$dot_loop:
$       lv_bc_dot = f$locate(".", lv_bc_expr)
$       if lv_bc_dot .lt. f$length(lv_bc_expr)
$       then
$           lv_bc_expr[lv_bc_dot, 1] := "_"
$           goto dot_loop
$       endif
$       return
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: emit "lv_cv_raw = <lv_bc_expr>", guarding plain
$! symbol names so an undefined one yields "".
$! -------------------------------------------------------------------------
$emit_value:
$       gosub expression
$       if lv_bc_simple
$       then
$           lv_bc_code = "lv_cv_raw = """""
$           gosub emit
$           lv_bc_code = "if f$type(" + lv_bc_expr + ") .nes. """""
$           gosub emit
$           lv_bc_code = "then"
$           gosub emit
$           lv_bc_code = "    lv_cv_raw = " + lv_bc_expr
$           gosub emit
$           lv_bc_code = "endif"
$           gosub emit
$       else
$           lv_bc_code = "lv_cv_raw = " + lv_bc_expr
$           gosub emit
$       endif
$       return
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: a line inside @dcl ... @enddcl.
$! -------------------------------------------------------------------------
$dcl_line:
$       if f$edit(lv_bc_line, "TRIM,UPCASE") .eqs. "@ENDDCL"
$       then
$           lv_bc_in_dcl = 0
$           return
$       endif
$       lv_bc_copy = f$edit(lv_bc_line, "TRIM")
$       if f$extract(0, 1, lv_bc_copy) .nes. "$" .and. lv_bc_copy .nes. ""
$       then
$           lv_bc_copy = "$       " + lv_bc_copy
$       endif
$       write 'lv_bc_out' lv_bc_copy
$       return
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: a directive line.  lv_bc_handled is false when the
$! "@" word is not a directive, so the line is ordinary text.
$! -------------------------------------------------------------------------
$directive:
$       lv_bc_handled = 1
$       lv_bc_word = f$edit(f$element(0, "(", f$extract(1, 99, -
                     lv_bc_trimmed)), "TRIM,UPCASE")
$       lv_bc_word = f$element(0, " ", lv_bc_word)
$       lv_bc_known = "/IF/ELSEIF/ELSE/ENDIF/UNLESS/ENDUNLESS/ISSET/" + -
                      "ENDISSET/FOREACH/ENDFOREACH/EXTENDS/SECTION/" + -
                      "ENDSECTION/YIELD/INCLUDE/DCL/PHP/"
$       if lv_bc_word .eqs. "" .or. -
           f$locate("/" + lv_bc_word + "/", lv_bc_known) .ge. -
           f$length(lv_bc_known)
$       then
$           lv_bc_handled = 0
$           return
$       endif
$!
$!      An inline @yield in a longer line is handled as text.
$!
$       if lv_bc_word .eqs. "YIELD" .and. -
           f$extract(f$length(lv_bc_trimmed), 1, " " + lv_bc_trimmed) .nes. ")"
$       then
$           lv_bc_handled = 0
$           return
$       endif
$       gosub directive_argument
$       gosub d_'lv_bc_word'
$       return
$!
$d_if:
$       lv_bc_expr = lv_bc_arg
$       gosub expression
$       lv_bc_if_depth = lv_bc_if_depth + 1
$       lv_bc_extra_'lv_bc_if_depth' = 0
$       lv_bc_code = "if " + lv_bc_expr
$       gosub emit
$       lv_bc_code = "then"
$       gosub emit
$       return
$!
$d_elseif:
$       lv_bc_expr = lv_bc_arg
$       gosub expression
$       lv_bc_extra_'lv_bc_if_depth' = lv_bc_extra_'lv_bc_if_depth' + 1
$       lv_bc_code = "else"
$       gosub emit
$       lv_bc_code = "if " + lv_bc_expr
$       gosub emit
$       lv_bc_code = "then"
$       gosub emit
$       return
$!
$d_else:
$       lv_bc_code = "else"
$       gosub emit
$       return
$!
$d_endif:
$d_endunless:
$d_endisset:
$       lv_bc_code = "endif"
$       gosub emit
$       if lv_bc_word .nes. "ENDIF"
$       then
$           return
$       endif
$       lv_bc_extra = lv_bc_extra_'lv_bc_if_depth'
$endif_loop:
$       if lv_bc_extra .le. 0
$       then
$           goto end_endif_loop
$       endif
$       gosub emit
$       lv_bc_extra = lv_bc_extra - 1
$       goto endif_loop
$end_endif_loop:
$       lv_bc_if_depth = lv_bc_if_depth - 1
$       return
$!
$d_unless:
$       lv_bc_expr = lv_bc_arg
$       gosub expression
$       lv_bc_code = "if .not. (" + lv_bc_expr + ")"
$       gosub emit
$       lv_bc_code = "then"
$       gosub emit
$       return
$!
$d_isset:
$       lv_bc_expr = lv_bc_arg
$       gosub expression
$       lv_bc_code = "if f$type(" + lv_bc_expr + ") .nes. """""
$       gosub emit
$       lv_bc_code = "then"
$       gosub emit
$       return
$!
$d_extends:
$       lv_bc_extends = 1
$       lv_bc_code = "lv_cv_extends = """ + lv_bc_name + """"
$       gosub emit
$       return
$!
$d_include:
$       lv_bc_code = "@laravel$illuminate:ViewFactory render " + lv_bc_name
$       gosub emit
$       return
$!
$d_section:
$       if lv_bc_rest .eqs. ""
$       then
$           lv_bc_sections = lv_bc_sections + 1
$           lv_bc_code = "@laravel$illuminate:ViewFactory section_start " + -
                         lv_bc_name
$           gosub emit
$           return
$       endif
$       lv_bc_expr = lv_bc_rest
$       gosub expression
$       lv_bc_code = "lv_view_arg == " + lv_bc_expr
$       gosub emit
$       lv_bc_code = "@laravel$illuminate:ViewFactory section_set " + lv_bc_name
$       gosub emit
$       return
$!
$d_endsection:
$       lv_bc_sections = lv_bc_sections - 1
$       lv_bc_code = "@laravel$illuminate:ViewFactory section_stop"
$       gosub emit
$       return
$!
$d_yield:
$       lv_bc_expr = lv_bc_rest
$       if lv_bc_expr .eqs. ""
$       then
$           lv_bc_expr = "'" + "'"
$       endif
$       gosub expression
$       lv_bc_code = "lv_view_arg == " + lv_bc_expr
$       gosub emit
$       lv_bc_code = "@laravel$illuminate:ViewFactory yield " + lv_bc_name
$       gosub emit
$       return
$!
$d_dcl:
$d_php:
$       lv_bc_in_dcl = 1
$       return
$!
$! @foreach (item in list): open a new subroutine for the loop body.
$!
$d_foreach:
$       lv_bc_item = f$edit(f$element(0, " ", f$edit(lv_bc_arg, "COMPRESS")), -
                     "LOWERCASE")
$       lv_bc_expr = f$edit(f$element(2, " ", f$edit(lv_bc_arg, "COMPRESS")), -
                     "TRIM")
$       gosub expression
$       lv_bc_list = lv_bc_expr
$       lv_bc_loops = lv_bc_loops + 1
$       lv_bc_n = lv_bc_loops
$       lv_bc_code = "gosub lv_cv_each_" + f$string(lv_bc_n)
$       gosub emit
$       lv_bc_stack = lv_bc_out + "," + lv_bc_stack
$       lv_bc_out = "LV_BC_EACH_" + f$string(lv_bc_n)
$       open/write 'lv_bc_out' 'lv_bc_scratch'_'lv_bc_n'.TMP
$       lv_bc_l = "lv_cv_each_" + f$string(lv_bc_n)
$       lv_bc_i = "lv_cv_i_" + f$string(lv_bc_n)
$       lv_bc_s = "lv_cv_sep_" + f$string(lv_bc_n)
$       lv_bc_v = "lv_cv_list_" + f$string(lv_bc_n)
$       lv_bc_f = "lv_cv_fields_" + f$string(lv_bc_n)
$       lv_bc_j = "lv_cv_j_" + f$string(lv_bc_n)
$       write 'lv_bc_out' "$!"
$       write 'lv_bc_out' "$! @foreach (", lv_bc_arg, ")"
$       write 'lv_bc_out' "$!"
$       write 'lv_bc_out' "$", lv_bc_l, ":"
$       lv_bc_code = lv_bc_v + " = """""
$       gosub emit
$       lv_bc_code = lv_bc_f + " = """""
$       gosub emit
$       lv_bc_code = lv_bc_s + " = "","""
$       gosub emit
$       if lv_bc_simple
$       then
$           lv_bc_code = "if f$type(" + lv_bc_list + ") .nes. """""
$           gosub emit
$           lv_bc_code = "then"
$           gosub emit
$           lv_bc_code = "    " + lv_bc_v + " = " + lv_bc_list
$           gosub emit
$           lv_bc_code = "endif"
$           gosub emit
$           lv_bc_code = "if f$type(" + lv_bc_list + "_fields) .nes. """""
$           gosub emit
$           lv_bc_code = "then"
$           gosub emit
$           lv_bc_code = "    " + lv_bc_f + " = " + lv_bc_list + "_fields"
$           gosub emit
$           lv_bc_code = "    " + lv_bc_s + " = lv_rs"
$           gosub emit
$           lv_bc_code = "endif"
$           gosub emit
$       else
$           lv_bc_code = lv_bc_v + " = " + lv_bc_list
$           gosub emit
$       endif
$       lv_bc_code = lv_bc_i + " = 0"
$       gosub emit
$       write 'lv_bc_out' "$", lv_bc_l, "_loop:"
$       lv_bc_code = "if " + lv_bc_v + " .eqs. """""
$       gosub emit
$       lv_bc_code = "then"
$       gosub emit
$       lv_bc_code = "    goto " + lv_bc_l + "_end"
$       gosub emit
$       lv_bc_code = "endif"
$       gosub emit
$       lv_bc_code = lv_bc_item + " = f$element(" + lv_bc_i + ", " + lv_bc_s + -
                     ", " + lv_bc_v + ")"
$       gosub emit
$       lv_bc_code = "if " + lv_bc_item + " .eqs. " + lv_bc_s
$       gosub emit
$       lv_bc_code = "then"
$       gosub emit
$       lv_bc_code = "    goto " + lv_bc_l + "_end"
$       gosub emit
$       lv_bc_code = "endif"
$       gosub emit
$       lv_bc_code = "loop_index = " + lv_bc_i
$       gosub emit
$       lv_bc_code = "loop_iteration = " + lv_bc_i + " + 1"
$       gosub emit
$       lv_bc_code = "loop_first = " + lv_bc_i + " .eq. 0"
$       gosub emit
$       lv_bc_code = "loop_last = f$element(" + lv_bc_i + " + 1, " + lv_bc_s + -
                     ", " + lv_bc_v + ") .eqs. " + lv_bc_s
$       gosub emit
$!
$!      Model collections: one symbol per field (user_name, ...).
$!
$       lv_bc_code = lv_bc_j + " = 0"
$       gosub emit
$       write 'lv_bc_out' "$", lv_bc_l, "_field:"
$       lv_bc_code = "if " + lv_bc_f + " .nes. """" .and. f$element(" + -
                     lv_bc_j + ", "","", " + lv_bc_f + ") .nes. "","""
$       gosub emit
$       lv_bc_code = "then"
$       gosub emit
$       lv_bc_code = "    lv_cv_field = f$element(" + lv_bc_j + ", "","", " + -
                     lv_bc_f + ")"
$       gosub emit
$       lv_bc_code = "    lv_cv_value = f$element(" + lv_bc_j + ", lv_us, " + -
                     lv_bc_item + ")"
$       gosub emit
$       lv_bc_code = "    if lv_cv_value .eqs. lv_us"
$       gosub emit
$       lv_bc_code = "    then"
$       gosub emit
$       lv_bc_code = "        lv_cv_value = """""
$       gosub emit
$       lv_bc_code = "    endif"
$       gosub emit
$       lv_bc_code = "    " + lv_bc_item + "_'lv_cv_field' = lv_cv_value"
$       gosub emit
$       lv_bc_code = "    " + lv_bc_j + " = " + lv_bc_j + " + 1"
$       gosub emit
$       lv_bc_code = "    goto " + lv_bc_l + "_field"
$       gosub emit
$       lv_bc_code = "endif"
$       gosub emit
$       return
$!
$! @endforeach: close the loop subroutine and resume the outer output.
$!
$d_endforeach:
$       lv_bc_n = f$integer(f$element(3, "_", lv_bc_out))
$       lv_bc_l = "lv_cv_each_" + f$string(lv_bc_n)
$       lv_bc_i = "lv_cv_i_" + f$string(lv_bc_n)
$       lv_bc_code = lv_bc_i + " = " + lv_bc_i + " + 1"
$       gosub emit
$       lv_bc_code = "goto " + lv_bc_l + "_loop"
$       gosub emit
$       write 'lv_bc_out' "$", lv_bc_l, "_end:"
$       lv_bc_code = "return"
$       gosub emit
$       close 'lv_bc_out'
$       lv_bc_out = f$element(0, ",", lv_bc_stack)
$       lv_bc_stack = lv_bc_stack - (lv_bc_out + ",")
$       return
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: an ordinary text line with its echoes.
$! -------------------------------------------------------------------------
$text_line:
$!
$!      A child view's text outside its sections is only layout whitespace,
$!      and a line holding nothing but a comment produces no output.
$!
$       if lv_bc_extends .and. lv_bc_sections .eq. 0 .and. -
           lv_bc_trimmed .eqs. "" .and. .not. lv_bc_in_comment
$       then
$           return
$       endif
$       if f$extract(0, 4, lv_bc_trimmed) .eqs. "{{--" .and. -
           f$locate("--}}", lv_bc_trimmed) .eq. f$length(lv_bc_trimmed) - 4
$       then
$           return
$       endif
$       lv_bc_rest = lv_bc_line
$       lv_bc_started = 0
$token_loop:
$       if lv_bc_in_comment
$       then
$           lv_bc_end = f$locate("--}}", lv_bc_rest)
$           if lv_bc_end .ge. f$length(lv_bc_rest)
$           then
$               goto end_token_loop
$           endif
$           lv_bc_in_comment = 0
$           lv_bc_rest = f$extract(lv_bc_end + 4, f$length(lv_bc_rest), -
                                   lv_bc_rest)
$           if f$edit(lv_bc_rest, "TRIM") .eqs. "" .and. .not. lv_bc_started
$           then
$               return
$           endif
$       endif
$!
$!      Find the earliest of "{{--", "{!!", "{{" and "@yield(".
$!
$       lv_bc_len = f$length(lv_bc_rest)
$       lv_bc_at = lv_bc_len
$       lv_bc_kind = ""
$       lv_bc_try = f$locate("{{--", lv_bc_rest)
$       if lv_bc_try .lt. lv_bc_at
$       then
$           lv_bc_at = lv_bc_try
$           lv_bc_kind = "COMMENT"
$       endif
$       lv_bc_try = f$locate("{!!", lv_bc_rest)
$       if lv_bc_try .lt. lv_bc_at
$       then
$           lv_bc_at = lv_bc_try
$           lv_bc_kind = "RAW"
$       endif
$       lv_bc_try = f$locate("{{", lv_bc_rest)
$       if lv_bc_try .lt. lv_bc_at
$       then
$           lv_bc_at = lv_bc_try
$           lv_bc_kind = "ECHO"
$       endif
$       lv_bc_try = f$locate("@yield(", lv_bc_rest)
$       if lv_bc_try .lt. lv_bc_at
$       then
$           lv_bc_at = lv_bc_try
$           lv_bc_kind = "YIELD"
$       endif
$!
$!      The literal text before the token.
$!
$       lv_bc_text = f$extract(0, lv_bc_at, lv_bc_rest)
$       if lv_bc_text .nes. "" .or. (.not. lv_bc_started .and. -
           lv_bc_kind .nes. "COMMENT")
$       then
$           str dcl_quote lv_bc_literal lv_bc_text
$           if lv_bc_started
$           then
$               lv_bc_code = "lv_cv_line = lv_cv_line + " + lv_bc_literal
$           else
$               lv_bc_code = "lv_cv_line = " + lv_bc_literal
$           endif
$           lv_bc_started = 1
$           gosub emit
$       endif
$       if lv_bc_kind .eqs. ""
$       then
$           goto end_token_loop
$       endif
$       if lv_bc_kind .eqs. "COMMENT"
$       then
$           lv_bc_in_comment = 1
$           lv_bc_rest = f$extract(lv_bc_at + 4, lv_bc_len, lv_bc_rest)
$           goto token_loop
$       endif
$       if .not. lv_bc_started
$       then
$           lv_bc_code = "lv_cv_line = """""
$           gosub emit
$           lv_bc_started = 1
$       endif
$       if lv_bc_kind .eqs. "YIELD"
$       then
$           lv_bc_tail = f$extract(lv_bc_at + 7, lv_bc_len, lv_bc_rest)
$           lv_bc_end = f$locate(")", lv_bc_tail)
$           lv_bc_trimmed = "(" + f$extract(0, lv_bc_end, lv_bc_tail) + ")"
$           gosub directive_argument
$           lv_bc_expr = lv_bc_rest
$           if lv_bc_expr .eqs. ""
$           then
$               lv_bc_expr = "'" + "'"
$           endif
$           lv_bc_rest = f$extract(lv_bc_end + 1, f$length(lv_bc_tail), -
                                   lv_bc_tail)
$           gosub expression
$           lv_bc_code = "lv_view_arg == " + lv_bc_expr
$           gosub emit
$           lv_bc_code = "@laravel$illuminate:ViewFactory yield_inline " + -
                         "lv_cv_yield " + lv_bc_name
$           gosub emit
$           lv_bc_code = "lv_cv_line = lv_cv_line + lv_cv_yield"
$           gosub emit
$           goto token_loop
$       endif
$       lv_bc_open_len = 2
$       lv_bc_closer = "}}"
$       if lv_bc_kind .eqs. "RAW"
$       then
$           lv_bc_open_len = 3
$           lv_bc_closer = "!!}"
$       endif
$       lv_bc_tail = f$extract(lv_bc_at + lv_bc_open_len, lv_bc_len, lv_bc_rest)
$       lv_bc_end = f$locate(lv_bc_closer, lv_bc_tail)
$       lv_bc_expr = f$extract(0, lv_bc_end, lv_bc_tail)
$       lv_bc_rest = f$extract(lv_bc_end + f$length(lv_bc_closer), -
                               f$length(lv_bc_tail), lv_bc_tail)
$       gosub emit_value
$       if lv_bc_kind .eqs. "RAW"
$       then
$           lv_bc_code = "lv_cv_line = lv_cv_line + f$string(lv_cv_raw)"
$           gosub emit
$       else
$           lv_bc_code = "str html lv_cv_html lv_cv_raw"
$           gosub emit
$           lv_bc_code = "lv_cv_line = lv_cv_line + lv_cv_html"
$           gosub emit
$       endif
$       goto token_loop
$end_token_loop:
$       if lv_bc_started
$       then
$           lv_bc_code = "write 'lv_out' lv_cv_line"
$           gosub emit
$       endif
$       return
$!
$!+
$! Description:   Compiles Blade templates into DCL command procedures.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
