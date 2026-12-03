$!
$! CONFIG_CACHE.COM - ARTISAN CONFIG:CACHE
$!
$! Usage:  ARTISAN CONFIG:CACHE
$!
$! Writes every configuration value to BOOTSTRAP/CACHE/CONFIG.COM, which is
$! run in place of the CONFIG files (and .ENV lookups) until CONFIG:CLEAR.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       config cache
$       component info "Configuration cached successfully."
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Create a cache file for faster configuration loading
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
