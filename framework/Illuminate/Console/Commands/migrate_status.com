$!
$! MIGRATE_STATUS.COM - ARTISAN MIGRATE:STATUS
$!
$! Usage:  ARTISAN MIGRATE:STATUS
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       @laravel$illuminate:migrator status
$       status = $status
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Show the status of each migration
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
