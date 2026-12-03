$!
$! ARTISAN.COM - The command-line interface (Laravel's artisan).
$!
$! Usage:  @ARTISAN command [arguments] [/qualifiers]
$!
$!      $       artisan :== @dka100:[www.myapp]artisan
$!      $       artisan list
$!      $       artisan serve /port=8000
$!      $       artisan make:controller UserController
$!      $       artisan route:list
$!
$! GNU-style options work too, for shells on other systems:
$!      $ dcl artisan.com serve --port=8000
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       here = f$environment("PROCEDURE")
$       app_dir = f$parse(here, , , "DEVICE") + f$parse(here, , , "DIRECTORY")
$       bootstrap = app_dir - "]" + ".BOOTSTRAP]APP.COM"
$       @'bootstrap'
$       status = $status
$       if .not. status
$       then
$           goto exit
$       endif
$!
$! The console kernel reads the command line from LV_ARGV.
$!
$       lv_argv = p1 + lv_us + p2 + lv_us + p3 + lv_us + p4 + lv_us + -
                  p5 + lv_us + p6 + lv_us + p7 + lv_us + p8
$       @laravel$illuminate:ConsoleKernel
$       status = $status
$       application terminate
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Artisan, the application's command-line interface.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
