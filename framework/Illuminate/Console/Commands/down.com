$!
$! DOWN.COM - ARTISAN DOWN
$!
$! Usage:  ARTISAN DOWN
$!
$! Creates STORAGE/FRAMEWORK/DOWN.; every request then answers 503.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       open/write marker LARAVEL$APP:[STORAGE.FRAMEWORK]DOWN.
$       write marker f$time()
$       close marker
$       component info "Application is now in maintenance mode."
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Put the application into maintenance mode
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
