$!
$! INSTALL.COM - Install Laravel for DCL from a ZIP file or BACKUP saveset.
$!
$! Usage:  @[.KIT]INSTALL [destination-directory] [SYSTEM|PROCESS]
$!
$! The PCSI kit (PRODUCT INSTALL LARAVEL) is the usual way to install;
$! this is for the ZIP archive and the BACKUP saveset, or to try the kit
$! without privileges.  Run it from the unpacked kit:
$!
$!      $ unzip "-V" laravel-for-dcl-0_0_1.zip      ! makes [.LARAVEL...]
$!      $ set default [.laravel]
$!      $ @[.kit]install                             ! SYS$COMMON:[LARAVEL]
$!
$! SYSTEM (the default) installs for everyone: it copies the kit to the
$! destination (default SYS$COMMON:[LARAVEL]), protects it W:RE, puts
$! LARAVEL$STARTUP.COM and LARAVEL$SHUTDOWN.COM in SYS$STARTUP and defines
$! the system logical names.  It needs SYSPRV and SYSNAM.
$!
$! PROCESS installs for you alone, with no privilege: it copies the kit
$! to a destination you can write (default: where the kit is, so nothing
$! is copied) and defines the logical names in your process table.  Add
$! the command it prints to your LOGIN.COM.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       in_here = f$environment("PROCEDURE")
$       in_kit = f$parse(in_here, , , "DEVICE") + f$parse(in_here, , , "DIRECTORY")
$       in_root = (in_kit - ".KIT]" - ".KIT>") + "]"
$       in_table = f$edit(p2, "UPCASE,TRIM")
$       if in_table .eqs. ""
$       then
$           in_table = "SYSTEM"
$       endif
$       in_destination = p1
$       if in_destination .eqs. ""
$       then
$           in_destination = "SYS$COMMON:[LARAVEL]"
$           if in_table .eqs. "PROCESS"
$           then
$               in_destination = in_root
$           endif
$       endif
$       if in_table .eqs. "SYSTEM" .and. -
           .not. (f$privilege("SYSPRV") .and. f$privilege("SYSNAM"))
$       then
$           write sys$error "%LARAVEL-E-NOPRIV, SYSPRV and SYSNAM are needed ", -
                "to install for the system; P2 = PROCESS installs for you"
$           status = %X10000024
$           goto exit
$       endif
$       write sys$output ""
$       write sys$output "   INFO  Installing Laravel for DCL 0.0.1 in ", -
            in_destination, "."
$       write sys$output ""
$!
$! 1. The files, unless the kit is already where it belongs.
$!
$       in_same = f$edit(f$parse(in_destination, , , "DEVICE", "NO_CONCEAL") + -
                  f$parse(in_destination, , , "DIRECTORY", "NO_CONCEAL"), -
                  "UPCASE") .eqs. -
                  f$edit(f$parse(in_root, , , "DEVICE", "NO_CONCEAL") + -
                  f$parse(in_root, , , "DIRECTORY", "NO_CONCEAL"), "UPCASE")
$       if .not. in_same
$       then
$           in_copy_tree = in_kit + "COPY_TREE.COM"
$           @'in_copy_tree' 'in_root' 'in_destination' laravel_copied
$           write sys$output f$fao("  files !60*. !UL copied", laravel_copied)
$           delete/symbol/global laravel_copied
$       endif
$!
$! 2. For the system: protection, and the startup procedures.
$!
$       in_open = in_destination - "]" - ">"
$       if in_table .eqs. "SYSTEM"
$       then
$           set security/protection=(s:rwed,o:rwed,g:re,w:re) -
                'in_open'...]*.*;*
$           copy 'in_kit'LARAVEL$STARTUP.COM SYS$COMMON:[SYS$STARTUP]
$           copy 'in_kit'LARAVEL$SHUTDOWN.COM SYS$COMMON:[SYS$STARTUP]
$           write sys$output f$fao("  startup procedures !47*. DONE")
$       endif
$!
$! 3. The logical names.
$!
$       in_startup = in_open + ".KIT]LARAVEL$STARTUP.COM"
$       @'in_startup' 'in_destination' 'in_table'
$       write sys$output f$fao("  logical names (!AS) !#*. DONE", -
            f$edit(in_table, "LOWERCASE"), 55 - f$length(in_table))
$       write sys$output ""
$       write sys$output "   INFO  Laravel for DCL is installed.  To finish:"
$       write sys$output ""
$       if in_table .eqs. "SYSTEM"
$       then
$           write sys$output "  Add to SYS$MANAGER:SYSTARTUP_VMS.COM:"
$           write sys$output "    $ @SYS$STARTUP:LARAVEL$STARTUP.COM ", in_destination
$           write sys$output "  Add to SYS$MANAGER:SYLOGIN.COM:"
$       else
$           write sys$output "  Add to your LOGIN.COM:"
$           write sys$output "    $ @", in_startup, " ", in_destination, " PROCESS"
$       endif
$       write sys$output "    $ @LARAVEL$ROOT:[KIT]LARAVEL$SYMBOLS.COM"
$       write sys$output "  Check the installation:"
$       write sys$output "    $ @LARAVEL$ROOT:[KIT]LARAVEL$IVP.COM"
$       write sys$output "  Then make an application:"
$       write sys$output "    $ laravel new blog"
$       write sys$output ""
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Installs Laravel for DCL from a ZIP or BACKUP kit.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
