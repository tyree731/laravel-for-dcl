$!
$! LARAVEL$IVP.COM - Installation verification procedure.
$!
$! Usage:  @LARAVEL$ROOT:[KIT]LARAVEL$IVP [root-directory]
$!
$! PRODUCT INSTALL runs this after installing the kit (unless you say
$! /NOTEST); you can run it any time.  It proves the kit works end to
$! end, as a user would use it:
$!
$!   1. makes a new application with LARAVEL NEW in a scratch directory
$!      under SYS$SCRATCH (the framework vendored, as by default)
$!   2. runs the framework's own tests ([TESTS] of the kit) and the new
$!      application's tests with its ARTISAN TEST
$!   3. deletes the scratch application
$!
$! root-directory is the kit; by default the directory above this one.
$! Nothing outside SYS$SCRATCH is written, and no privilege is needed.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       on control_y then goto cleanup
$       iv_here = f$environment("PROCEDURE")
$       iv_root = p1
$       if iv_root .eqs. ""
$       then
$           iv_root = f$parse(iv_here, , , "DEVICE") + -
                      (f$parse(iv_here, , , "DIRECTORY") - ".KIT]" - ".KIT>") + "]"
$       endif
$       iv_open = iv_root - "]" - ">"
$       iv_laravel = iv_open + "]LARAVEL.COM"
$       iv_tests = iv_open + ".TESTS]"
$       if f$search(iv_laravel) .eqs. ""
$       then
$           write sys$error "%LARAVEL-E-NOKIT, LARAVEL.COM not found in ", iv_root
$           status = %X10000002
$           goto exit
$       endif
$       iv_drain = f$search(iv_laravel)
$       write sys$output ""
$       write sys$output "   INFO  Laravel for DCL installation verification."
$!
$! A scratch directory of our own for the application.
$!
$       iv_scratch = f$parse("SYS$SCRATCH:", , , "DEVICE") + -
                     f$parse("SYS$SCRATCH:", , , "DIRECTORY")
$       iv_name = "LARAVEL_IVP_" + f$getjpi("", "PID")
$       iv_default = f$environment("DEFAULT")
$       set default 'iv_scratch'
$       iv_app = (iv_scratch - "]" - ">") + "." + iv_name + "]"
$       @'iv_laravel' new 'iv_name' /force
$       if .not. $status
$       then
$           status = $status
$           goto cleanup
$       endif
$!
$! The framework's tests, then the application's.
$!
$       iv_artisan = iv_app + "ARTISAN.COM"
$       @'iv_artisan' test "/PATH=''iv_tests'"
$       status = $status
$       @'iv_artisan' test
$       if .not. $status
$       then
$           status = $status
$       endif
$cleanup:
$       set default 'iv_default'
$       if f$type(iv_app) .nes. ""
$       then
$           gosub delete_application
$       endif
$       write sys$output ""
$       if status
$       then
$           write sys$output "   INFO  Installation verification succeeded."
$       else
$           write sys$output "   ERROR  Installation verification failed."
$       endif
$       write sys$output ""
$       goto exit
$fail:
$       status = $status
$       goto cleanup
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: delete the scratch application.
$! -------------------------------------------------------------------------
$!
$delete_application:
$       iv_delete_tree = iv_open + ".KIT]DELETE_TREE.COM"
$       @'iv_delete_tree' 'iv_app'
$       return
$!
$!+
$! Description:   Installation verification for Laravel for DCL.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
