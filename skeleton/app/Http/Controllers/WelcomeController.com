$!
$! APP/HTTP/CONTROLLERS/WELCOMECONTROLLER.COM
$!
$! A controller is a command procedure whose methods are subroutines; the
$! router passes the method name as P1.  Symbols set here are visible to
$! the view, so they are its data.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       call 'p1'
$       status = $status
$       exit status + (0 * f$verify(old_verify))
$!
$! GET / - the welcome page.
$!
$index: subroutine
$       config get app_name app.name "Laravel"
$       framework_version = lv_version
$       vms_version = f$getsyi("VERSION")
$       node = f$getsyi("NODENAME")
$       view welcome
$       exit $status
$       endsubroutine
$!
$!+
$! Description:   The welcome page.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
