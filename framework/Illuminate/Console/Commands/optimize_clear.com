$!
$! OPTIMIZE_CLEAR.COM - ARTISAN OPTIMIZE:CLEAR
$!
$! Usage:  ARTISAN OPTIMIZE:CLEAR
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       component info "Clearing cached bootstrap files."
$       config clear
$       component task "config" "DONE"
$       route clear
$       component task "routes" "DONE"
$       @laravel$illuminate:ViewFactory clear
$       component task "views" "DONE"
$       write sys$output ""
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Remove the cached bootstrap files
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
