$!
$! ROUTE_CACHE.COM - ARTISAN ROUTE:CACHE
$!
$! Usage:  ARTISAN ROUTE:CACHE
$!
$! Writes the route table to BOOTSTRAP/CACHE/ROUTES.COM, which is run in
$! place of the route files until ARTISAN ROUTE:CLEAR.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       route clear
$       route load
$       route cache
$       component info "Routes cached successfully."
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Create a route cache file for faster route registration
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
