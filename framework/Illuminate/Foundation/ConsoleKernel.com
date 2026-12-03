$!
$! ConsoleKernel.com - Run an Artisan command.
$!
$! Usage:  @LARAVEL$ILLUMINATE:ConsoleKernel     (from ARTISAN.COM)
$!         CONSOLE COMMAND name action [/PURPOSE=text]
$!
$! ARTISAN.COM packs its parameters into LV_ARGV; the first is the command
$! name ("route:list"), which names a procedure on the LARAVEL$COMMANDS
$! search list with ":" replaced by "_" (ROUTE_LIST.COM).  Application
$! commands in APP/CONSOLE/COMMANDS come first, so they can override the
$! framework's.  A command finds its arguments in LV_ARG_2 ... LV_ARG_n
$! and its qualifiers in LV_Q_name (see ARGS.COM).
$!
$! ROUTES/CONSOLE.COM can also define "closure" commands, a DCL command
$! line run as the command (Laravel's Artisan::command()):
$!
$!      $       console command hello "write sys$output ""Hello!""" -
$!                  /purpose="Say hello"
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       console :== @laravel$illuminate:ConsoleKernel
$       component :== @laravel$illuminate:components
$       if f$edit(p1, "UPCASE") .eqs. "COMMAND"
$       then
$           gosub define_command
$           goto exit
$       endif
$!
$! Load the closure commands, then find the command.
$!
$       if f$type(lv_console_commands) .eqs. ""
$       then
$           lv_console_commands == ""
$           if lv_app_commands .nes. ""
$           then
$               lv_ck_file = "LARAVEL$APP:[ROUTES]" + lv_app_commands + ".COM"
$               file exists lv_ck_found 'lv_ck_file'
$               if lv_ck_found .nes. ""
$               then
$                   @'lv_ck_file'
$               endif
$           endif
$       endif
$       lv_argn = 1
$       lv_argq = ""
$       @laravel$illuminate:args
$       lv_ck_command = f$edit(lv_arg_1, "LOWERCASE,COLLAPSE")
$       if lv_ck_command .eqs. "" .or. f$type(lv_q_help) .nes. ""
$       then
$           lv_ck_command = "list"
$       endif
$!
$!      "artisan --version" (or -V, or /VERSION), as in Laravel.
$!
$       if lv_ck_command .eqs. "--version" .or. lv_ck_command .eqs. "-v" .or. -
           lv_ck_command .eqs. "/version" .or. f$type(lv_q_version) .nes. ""
$       then
$           write sys$output "Laravel for DCL Framework ", lv_version
$           goto exit
$       endif
$!
$!      Any other option where a command name belongs is not a command
$!      (and would make an invalid symbol name below).
$!
$       lv_ck_name_ok = f$extract(0, 1, lv_ck_command) .nes. "-" .and. -
                        f$extract(0, 1, lv_ck_command) .nes. "/"
$       if .not. lv_ck_name_ok
$       then
$           write sys$error ""
$           write sys$error "  ERROR  Command """, lv_ck_command, -
                """ is not defined."
$           write sys$error ""
$           status = %X10000002
$           goto exit
$       endif
$       lv_ck_symbol = lv_ck_command
$       gosub command_symbol
$       if f$type(lv_console_'lv_ck_symbol') .nes. ""
$       then
$           lv_ck_action = lv_console_'lv_ck_symbol'
$           'lv_ck_action'
$           status = $status
$           goto exit
$       endif
$       file exists lv_ck_found "LARAVEL$COMMANDS:''lv_ck_symbol'.COM"
$       lv_ck_file = lv_ck_found
$       if lv_ck_file .eqs. ""
$       then
$           write sys$error ""
$           write sys$error "  ERROR  Command """, lv_ck_command, -
                """ is not defined."
$           write sys$error ""
$           status = %X10000002
$           goto exit
$       endif
$       @'lv_ck_file'
$       status = $status
$       goto exit
$fail:
$       status = $status
$exit:
$       @laravel$illuminate:args restore
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: "make:controller" -> MAKE_CONTROLLER.
$! -------------------------------------------------------------------------
$command_symbol:
$       lv_ck_symbol = f$edit(lv_ck_symbol, "UPCASE,COLLAPSE")
$colon_loop:
$       lv_ck_at = f$locate(":", lv_ck_symbol)
$       if lv_ck_at .lt. f$length(lv_ck_symbol)
$       then
$           lv_ck_symbol[lv_ck_at, 1] := "_"
$           goto colon_loop
$       endif
$       return
$!
$! -------------------------------------------------------------------------
$! CONSOLE COMMAND: register a closure command.
$! -------------------------------------------------------------------------
$define_command:
$       lv_argv = p1 + lv_us + p2 + lv_us + p3 + lv_us + p4 + lv_us + -
                  p5 + lv_us + p6 + lv_us + p7 + lv_us + p8
$       lv_argn = 3
$       lv_argq = ""
$       @laravel$illuminate:args
$       lv_ck_symbol = lv_arg_2
$       gosub command_symbol
$       lv_console_'lv_ck_symbol' == lv_arg_3
$       lv_console_'lv_ck_symbol'_purpose == ""
$       if f$type(lv_q_purpose) .nes. ""
$       then
$           lv_console_'lv_ck_symbol'_purpose == lv_q_purpose
$       endif
$       lv_console_commands == lv_console_commands + -
                               f$edit(lv_arg_2, "LOWERCASE") + ","
$       return
$!
$!+
$! Description:   Dispatches Artisan commands.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!     3-DEC-2026  0.0.1  ARTISAN --VERSION; reject names like "--x".
$!-
