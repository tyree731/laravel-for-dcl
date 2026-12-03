$!
$! CONFIG_SHOW.COM - ARTISAN CONFIG:SHOW
$!
$! Usage:  ARTISAN CONFIG:SHOW [prefix]          (e.g. ARTISAN CONFIG:SHOW app)
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       prefix = f$edit(lv_arg_2, "LOWERCASE")
$       write sys$output ""
$       config show 'prefix'
$       write sys$output ""
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Display all of the values for a given configuration file
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
