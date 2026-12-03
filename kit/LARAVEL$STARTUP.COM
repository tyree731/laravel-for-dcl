$!
$! LARAVEL$STARTUP.COM - Define the logical names for Laravel for DCL.
$!
$! Usage:  @SYS$STARTUP:LARAVEL$STARTUP [root-directory] [SYSTEM|PROCESS]
$!
$! Add this line to SYS$MANAGER:SYSTARTUP_VMS.COM:
$!
$!      $ @SYS$STARTUP:LARAVEL$STARTUP.COM
$!
$! root-directory is where the kit was installed, by default
$! SYS$COMMON:[LARAVEL] (where PRODUCT INSTALL puts it).  The names are
$! defined in the system table (needs SYSNAM), or with PROCESS in the
$! process table, which needs no privilege: that is how a kit unpacked in
$! your own directory, or on a system you do not manage, is used.
$!
$!      LARAVEL$ROOT        the kit:  LARAVEL$ROOT:[000000]LARAVEL.COM,
$!                          LARAVEL$ROOT:[SKELETON], [TESTS], [KIT]
$!      LARAVEL$FRAMEWORK   the framework, shared by applications made
$!                          with LARAVEL NEW /NOVENDOR
$!
$! Both are concealed, rooted names: a rooted name cannot be defined in
$! terms of another, so each is built from the physical device and
$! directory.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       ls_root = p1
$       if ls_root .eqs. ""
$       then
$           ls_root = "SYS$COMMON:[LARAVEL]"
$       endif
$       ls_table = f$edit(p2, "UPCASE,TRIM")
$       if ls_table .eqs. ""
$       then
$           ls_table = "SYSTEM"
$       endif
$       if ls_table .nes. "SYSTEM" .and. ls_table .nes. "PROCESS"
$       then
$           write sys$error "%LARAVEL-E-BADTABLE, P2 must be SYSTEM or PROCESS"
$           status = %X10000002
$           goto exit
$       endif
$       if ls_table .eqs. "SYSTEM" .and. .not. f$privilege("SYSNAM")
$       then
$           write sys$error "%LARAVEL-E-NOPRIV, SYSNAM is needed for ", -
                "system logical names; use P2 = PROCESS"
$           status = %X10000024
$           goto exit
$       endif
$!
$! The physical device and directory, with any concealed name taken out:
$! SYS$COMMON:[LARAVEL] is DSA0:[SYS0.SYSCOMMON.][LARAVEL], which becomes
$! DSA0:[SYS0.SYSCOMMON.LARAVEL].
$!
$       ls_device = f$parse(ls_root, , , "DEVICE", "NO_CONCEAL")
$       ls_directory = f$parse(ls_root, , , "DIRECTORY", "NO_CONCEAL")
$       if ls_device .eqs. "" .or. ls_directory .eqs. ""
$       then
$           write sys$error "%LARAVEL-E-DNF, Laravel for DCL is not in ", ls_root
$           status = %X10000002
$           goto exit
$       endif
$       ls_join = f$locate(".][", ls_directory)
$       if ls_join .lt. f$length(ls_directory)
$       then
$           ls_directory = f$extract(0, ls_join + 1, ls_directory) + -
                           f$extract(ls_join + 3, 999, ls_directory)
$       endif
$       ls_open = ls_device + (ls_directory - "]" - ">")
$       ls_check = ls_open + ".FRAMEWORK.ILLUMINATE.FOUNDATION]APPLICATION.COM"
$       if f$search(ls_check) .eqs. ""
$       then
$           write sys$error "%LARAVEL-E-NOKIT, no framework under ", ls_root
$           status = %X10000002
$           goto exit
$       endif
$       ls_drain = f$search(ls_check)
$       ls_mode = "/system/executive_mode"
$       if ls_table .eqs. "PROCESS"
$       then
$           ls_mode = "/process"
$       endif
$       define'ls_mode'/nolog/translation=(concealed,terminal) -
            laravel$root 'ls_open'.]
$       define'ls_mode'/nolog/translation=(concealed,terminal) -
            laravel$framework 'ls_open'.FRAMEWORK.]
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   System startup for Laravel for DCL.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
