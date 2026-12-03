$!
$! MAKE_MIDDLEWARE.COM - ARTISAN MAKE:MIDDLEWARE
$!
$! Usage:  ARTISAN MAKE:MIDDLEWARE name
$!
$! Creates the middleware from the stub LARAVEL$FRAMEWORK:[STUBS]MIDDLEWARE.STUB.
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
$       lv_gen_path = "app/Http/Middleware/" + lv_gen_class + ".com"
$       target = "LARAVEL$APP:[APP.HTTP.MIDDLEWARE]" + lv_gen_class + ".COM"
$       @laravel$illuminate:generator middleware "''target'" "Middleware"
$       status = $status
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Create a new HTTP middleware class
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
