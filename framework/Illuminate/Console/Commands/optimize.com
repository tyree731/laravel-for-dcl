$!
$! OPTIMIZE.COM - ARTISAN OPTIMIZE
$!
$! Usage:  ARTISAN OPTIMIZE        (CONFIG:CACHE, ROUTE:CACHE and VIEW:CACHE)
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       component info "Caching framework bootstrap, configuration, and metadata."
$       config cache
$       component task "config" "DONE"
$       route clear
$       route load
$       route cache
$       component task "routes" "DONE"
$!
$!      VIEW:CACHE is a procedure, so its output is silenced for the
$!      process (a /USER_MODE name lasts only for the next image).
$!
$       define/process/nolog sys$output nla0:
$       set noon
$       @laravel$commands:view_cache
$       set on
$       deassign/process sys$output
$       component task "views" "DONE"
$       write sys$output ""
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Cache the framework bootstrap files
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
