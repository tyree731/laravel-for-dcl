$!
$! MAKE_CONTROLLER.COM - ARTISAN MAKE:CONTROLLER
$!
$! Usage:  ARTISAN MAKE:CONTROLLER name
$!
$! Creates the controller from the stub LARAVEL$FRAMEWORK:[STUBS]CONTROLLER.STUB.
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
$       str studly lv_gen_class lv_gen_input
$       str snake lv_gen_name lv_gen_class
$       lv_gen_path = "app/Http/Controllers/" + lv_gen_class + ".com"
$       target = "LARAVEL$APP:[APP.HTTP.CONTROLLERS]" + lv_gen_class + ".COM"
$       @laravel$illuminate:generator controller "''target'" "Controller"
$       status = $status
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Create a new controller class
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
