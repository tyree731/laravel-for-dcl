$!
$! LARAVEL$SYMBOLS.COM - Commands for Laravel for DCL users.
$!
$! Usage:  @LARAVEL$ROOT:[KIT]LARAVEL$SYMBOLS
$!
$! Put it in SYS$MANAGER:SYLOGIN.COM (for everyone) or your LOGIN.COM.
$! It defines:
$!
$!      LARAVEL     the installer:  $ laravel new blog
$!      ARTISAN     ARTISAN.COM of the application in the default
$!                  directory:  $ artisan serve   (rather than @artisan)
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       if f$trnlnm("LARAVEL$ROOT") .eqs. ""
$       then
$           write sys$error "%LARAVEL-W-NOROOT, LARAVEL$ROOT is not defined; ", -
                "run SYS$STARTUP:LARAVEL$STARTUP.COM"
$           status = %X10000000
$           goto exit
$       endif
$       laravel :== @LARAVEL$ROOT:[000000]LARAVEL.COM
$       artisan :== @SYS$DISK:[]ARTISAN.COM
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Foreign commands for Laravel for DCL.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
