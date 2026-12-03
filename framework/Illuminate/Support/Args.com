$!
$! Args.com - Split a helper's parameters into arguments and qualifiers.
$!
$! Command procedures cannot declare qualifiers, so DCL passes text such as
$! "/NAME=users.show" through as an ordinary parameter.  Every framework
$! helper hands its P1-P8 to this procedure, which sorts them into
$! positional arguments and qualifiers, the way the CLI does for real verbs.
$!
$! The caller packs its parameters into the local symbol LV_ARGV, separated
$! by the unit separator LV_US (ASCII 31).  Packing (rather than passing
$! the values again as parameters) keeps embedded quotes intact:
$!
$!      $       lv_argv = p1 + lv_us + p2 + lv_us + p3 + lv_us + p4 + -
$!                        lv_us + p5 + lv_us + p6 + lv_us + p7 + lv_us + p8
$!      $       lv_argn = 2
$!      $       @laravel$illuminate:args
$!
$! LV_ARGN (optional, default 0) is how many leading parameters are always
$! positional, even when they begin with "/" (a URI such as "/users").
$! LV_ARGQ (optional) lists the qualifier names the helper accepts, as
$! "STATUS,ROUTE"; when it is set, any other "/name" stays an argument, so
$! REDIRECT "/home" is a URI and not the qualifier /HOME.  Set both in
$! every helper: as locals they are otherwise inherited from the caller.
$! After those, a parameter is a qualifier only when it starts with "/" or
$! "--" followed by a valid name; "/users/{id}" stays an argument.  Give
$! one qualifier per parameter, separated by spaces: /NAME=x /MIDDLEWARE=y.
$!
$! Results (global symbols):
$!
$!      LV_ARGC         number of positional arguments
$!      LV_ARG_n        positional argument n (1-8), qualifiers removed
$!      LV_Q_name       value of qualifier /name (or --name); "TRUE" for a
$!                      bare /name and "FALSE" for /NOname.  Parentheses
$!                      around a value list are removed: /X=(A,B) gives "A,B".
$!                      Dashes in names become underscores: --no-cache gives
$!                      LV_Q_CACHE = "FALSE".
$!      LV_Q_LIST       comma list of the qualifier names that were set
$!
$! The results are global, so a helper that calls another helper would
$! lose its own.  Parsing therefore first saves the current results under
$! the caller's procedure depth, and every helper ends with
$!
$!      $       @laravel$illuminate:args restore
$!
$! which puts back what was saved at its depth: the results of the helper
$! that called it.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       if f$type(lv_us) .eqs. ""
$       then
$           goto exit
$       endif
$       lv_level = f$environment("DEPTH") - 1
$       if f$type(lv_q_list) .eqs. ""
$       then
$           lv_q_list == ""
$       endif
$       if f$type(lv_argc) .eqs. ""
$       then
$           lv_argc == 0
$       endif
$       if f$edit(p1, "UPCASE,TRIM") .eqs. "RESTORE"
$       then
$           gosub restore
$           goto exit
$       endif
$       gosub save
$       gosub forget
$       lv_name_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_$-"
$       if f$type(lv_argn) .eqs. ""
$       then
$           lv_argn = 0
$       endif
$       if f$type(lv_argq) .eqs. ""
$       then
$           lv_argq = ""
$       endif
$       lv_i = 0
$split_loop:
$       if lv_i .ge. 8
$       then
$           goto end_split_loop
$       endif
$       lv_item = f$element(lv_i, lv_us, lv_argv)
$       lv_i = lv_i + 1
$       if lv_item .eqs. lv_us .or. lv_item .eqs. ""
$       then
$           goto split_loop
$       endif
$       lv_lead = f$extract(0, 1, lv_item)
$       if f$extract(0, 2, lv_item) .eqs. "--"
$       then
$           lv_lead = "--"
$       endif
$       lv_qual = f$extract(f$length(lv_lead), 999, lv_item)
$       lv_eq = f$locate("=", lv_qual)
$       lv_name = f$edit(f$extract(0, lv_eq, lv_qual), "UPCASE")
$       lv_positional = lv_argc .lt. lv_argn
$       if lv_argq .nes. "" .and. -
           f$locate("," + lv_name + ",", "," + lv_argq + ",") .ge. -
           f$length("," + lv_argq + ",")
$       then
$           lv_positional = 1
$       endif
$       if (lv_lead .nes. "/" .and. lv_lead .nes. "--") .or. lv_name .eqs. ""
$       then
$           lv_positional = 1
$       endif
$!
$!      "/users/{id}" is a URI, not a qualifier: a qualifier name may only
$!      hold letters, digits, "_", "$" and "-".
$!
$       lv_k = 0
$name_loop:
$       if lv_positional .or. lv_k .ge. f$length(lv_name)
$       then
$           goto end_name_loop
$       endif
$       if f$locate(f$extract(lv_k, 1, lv_name), lv_name_chars) .ge. -
           f$length(lv_name_chars)
$       then
$           lv_positional = 1
$       endif
$       lv_k = lv_k + 1
$       goto name_loop
$end_name_loop:
$       if lv_positional
$       then
$           lv_argc == lv_argc + 1
$           lv_arg_'lv_argc' == lv_item
$           goto split_loop
$       endif
$!
$!      The value is everything after the first "=", so it may itself
$!      contain "/" (/TO=/home).
$!
$       lv_value = "TRUE"
$       if lv_eq .lt. f$length(lv_qual)
$       then
$           lv_value = f$extract(lv_eq + 1, 999, lv_qual)
$           if f$extract(0, 1, lv_value) .eqs. "("
$           then
$               lv_value = lv_value - "(" - ")"
$           endif
$       endif
$!
$!      Dashes become underscores so the name is a valid symbol name.
$!
$dash_loop:
$       lv_dash = f$locate("-", lv_name)
$       if lv_dash .ge. f$length(lv_name)
$       then
$           goto end_dash_loop
$       endif
$       lv_name[lv_dash, 1] := "_"
$       goto dash_loop
$end_dash_loop:
$       if lv_eq .ge. f$length(lv_qual) .and. -
           f$extract(0, 2, lv_name) .eqs. "NO" .and. -
           f$length(lv_name) .gt. 2
$       then
$           lv_name = f$extract(2, 999, lv_name)
$           if f$extract(0, 1, lv_name) .eqs. "_"
$           then
$               lv_name = f$extract(1, 999, lv_name)
$           endif
$           lv_value = "FALSE"
$       endif
$       lv_q_'lv_name' == lv_value
$       if lv_q_list .eqs. ""
$       then
$           lv_q_list == lv_name
$       else
$           lv_q_list == lv_q_list + "," + lv_name
$       endif
$       goto split_loop
$end_split_loop:
$!
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!
$! -------------------------------------------------------------------------
$! Internal subroutines.
$! -------------------------------------------------------------------------
$!
$! Forget the qualifiers and arguments left behind by the previous call.
$!
$forget:
$       lv_i = 0
$forget_loop:
$       lv_name = f$element(lv_i, ",", lv_q_list)
$       if lv_name .eqs. "," .or. lv_name .eqs. ""
$       then
$           goto end_forget_loop
$       endif
$       if f$type(lv_q_'lv_name') .nes. ""
$       then
$           delete/symbol/global lv_q_'lv_name'
$       endif
$       lv_i = lv_i + 1
$       goto forget_loop
$end_forget_loop:
$       lv_q_list == ""
$       lv_argc == 0
$       lv_i = 0
$clear_loop:
$       lv_i = lv_i + 1
$       if lv_i .gt. 8
$       then
$           goto end_clear_loop
$       endif
$       lv_arg_'lv_i' == ""
$       goto clear_loop
$end_clear_loop:
$       return
$!
$! Classify each packed parameter.  Empty parameters are skipped, so
$! trailing omitted parameters do not count as arguments.
$!
$!
$! SAVE: before parsing, keep the results that are about to be replaced
$! (those of the helper that called this helper) in the global
$! LV_ARGS_SAVED_<level>, as "argc US arg1 US ... US arg8" followed by one
$! "name US value" record per qualifier, records separated by LV_RS.
$!
$save:
$       lv_saved = f$string(lv_argc)
$       lv_i = 0
$save_arg_loop:
$       lv_i = lv_i + 1
$       if lv_i .gt. 8
$       then
$           goto end_save_arg_loop
$       endif
$       lv_value = ""
$       if f$type(lv_arg_'lv_i') .nes. ""
$       then
$           lv_value = lv_arg_'lv_i'
$       endif
$       lv_saved = lv_saved + lv_us + lv_value
$       goto save_arg_loop
$end_save_arg_loop:
$       lv_i = 0
$save_q_loop:
$       lv_name = f$element(lv_i, ",", lv_q_list)
$       lv_i = lv_i + 1
$       if lv_name .eqs. "," .or. lv_name .eqs. ""
$       then
$           goto end_save_q_loop
$       endif
$       lv_saved = lv_saved + lv_rs + lv_name + lv_us + lv_q_'lv_name'
$       goto save_q_loop
$end_save_q_loop:
$       lv_args_saved_'lv_level' == lv_saved
$       return
$!
$! RESTORE: put back what SAVE kept for this level, if anything.
$!
$restore:
$       if f$type(lv_args_saved_'lv_level') .eqs. ""
$       then
$           return
$       endif
$       lv_saved = lv_args_saved_'lv_level'
$       delete/symbol/global lv_args_saved_'lv_level'
$       gosub forget
$       lv_head = f$element(0, lv_rs, lv_saved)
$       lv_argc == f$integer(f$element(0, lv_us, lv_head))
$       lv_i = 0
$restore_arg_loop:
$       lv_i = lv_i + 1
$       if lv_i .gt. 8
$       then
$           goto end_restore_arg_loop
$       endif
$       lv_arg_'lv_i' == f$element(lv_i, lv_us, lv_head)
$       goto restore_arg_loop
$end_restore_arg_loop:
$       lv_i = 0
$restore_q_loop:
$       lv_i = lv_i + 1
$       lv_record = f$element(lv_i, lv_rs, lv_saved)
$       if lv_record .eqs. lv_rs
$       then
$           return
$       endif
$       lv_name = f$element(0, lv_us, lv_record)
$       lv_q_'lv_name' == f$extract(f$length(lv_name) + 1, 999, lv_record)
$       if lv_q_list .eqs. ""
$       then
$           lv_q_list == lv_name
$       else
$           lv_q_list == lv_q_list + "," + lv_name
$       endif
$       goto restore_q_loop
$!+
$! Description:   Qualifier and argument parser shared by all helpers.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
