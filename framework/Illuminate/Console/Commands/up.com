$!
$! UP.COM - ARTISAN UP
$!
$! Usage:  ARTISAN UP
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       file exists lv_found "LARAVEL$APP:[STORAGE.FRAMEWORK]DOWN."
$       if lv_found .eqs. ""
$       then
$           component info "Application is already up."
$           goto exit
$       endif
$       file delete "LARAVEL$APP:[STORAGE.FRAMEWORK]DOWN."
$       component info "Application is now live."
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Bring the application out of maintenance mode
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
