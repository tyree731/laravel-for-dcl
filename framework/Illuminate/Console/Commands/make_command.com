$!
$! MAKE_COMMAND.COM - ARTISAN MAKE:COMMAND
$!
$! Usage:  ARTISAN MAKE:COMMAND name
$!
$! Creates the console command from the stub LARAVEL$FRAMEWORK:[STUBS]COMMAND.STUB.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       if lv_arg_2 .eqs. ""
$       then
$           component error "Not enough arguments (missing: ""name"")."
$           status = %X10000002
$           goto exit
$       endif
$       lv_gen_input = lv_arg_2
$       str snake lv_gen_name lv_gen_input
$       lv_gen_class = lv_gen_name
$       lv_gen_path = "app/Console/Commands/" + lv_gen_name + ".com"
$       target = "LARAVEL$APP:[APP.CONSOLE.COMMANDS]" + lv_gen_name + ".COM"
$       @laravel$illuminate:generator command "''target'" "Console command"
$       status = $status
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Create a new Artisan command
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
