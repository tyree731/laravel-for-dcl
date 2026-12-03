$!
$! LARAVEL$SHUTDOWN.COM - Remove the logical names of Laravel for DCL.
$!
$! Usage:  @SYS$STARTUP:LARAVEL$SHUTDOWN [SYSTEM|PROCESS]
$!
$! Undoes LARAVEL$STARTUP.COM.  Services an application defined with
$! LARAVEL$SERVICE.COM are left alone: remove them with
$! @LARAVEL$ROOT:[KIT]LARAVEL$SERVICE REMOVE name.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       sd_table = f$edit(p1, "UPCASE,TRIM")
$       if sd_table .eqs. ""
$       then
$           sd_table = "SYSTEM"
$       endif
$       sd_names = "LARAVEL$FRAMEWORK,LARAVEL$ROOT"
$       sd_i = 0
$name_loop:
$       sd_name = f$element(sd_i, ",", sd_names)
$       sd_i = sd_i + 1
$       if sd_name .eqs. ","
$       then
$           goto exit
$       endif
$       if f$trnlnm(sd_name, "LNM$" + sd_table) .nes. ""
$       then
$           if sd_table .eqs. "SYSTEM"
$           then
$               deassign/system/executive_mode 'sd_name'
$           else
$               deassign/process 'sd_name'
$           endif
$       endif
$       goto name_loop
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   System shutdown for Laravel for DCL.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
