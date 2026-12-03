$!
$! PUBLIC/INDEX.COM - The front controller (Laravel's public/index.php).
$!
$! The TCP/IP service created by ARTISAN SERVE runs this procedure in a
$! fresh network process for every connection; the client is on SYS$NET.
$! It boots the application and hands the request to the HTTP kernel.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       here = f$environment("PROCEDURE")
$       public_dir = f$parse(here, , , "DEVICE") + f$parse(here, , , "DIRECTORY")
$       bootstrap = public_dir - ".PUBLIC]" + ".BOOTSTRAP]APP.COM"
$       @'bootstrap'
$       status = $status
$       if .not. status
$       then
$           goto exit
$       endif
$       @laravel$illuminate:HttpKernel
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Front controller run by the TCP/IP service per request.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
