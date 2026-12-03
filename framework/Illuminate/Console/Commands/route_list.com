$!
$! ROUTE_LIST.COM - ARTISAN ROUTE:LIST
$!
$! Usage:  ARTISAN ROUTE:LIST [/METHOD=m] [/PATH=p] [/NAME=n]
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       route load
$!
$!      ROUTE LIST parses qualifiers of its own, which would forget this
$!      command's, so pass them on.  Quoted, so their values keep any case.
$!
$       lv_rl_quals = "METHOD,PATH,NAME"
$       lv_rl_i = 0
$qualifier_loop:
$       lv_rl_q = f$element(lv_rl_i, ",", lv_rl_quals)
$       lv_rl_i = lv_rl_i + 1
$       if lv_rl_q .eqs. ","
$       then
$           goto end_qualifier_loop
$       endif
$       lv_rl_'lv_rl_q' = ""
$       if f$type(lv_q_'lv_rl_q') .nes. ""
$       then
$           lv_rl_'lv_rl_q' = "/" + lv_rl_q + "=" + lv_q_'lv_rl_q'
$       endif
$       goto qualifier_loop
$end_qualifier_loop:
$       route list "''lv_rl_method'" "''lv_rl_path'" "''lv_rl_name'"
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   List all registered routes
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!     3-DEC-2026  0.0.1  Pass /METHOD, /PATH and /NAME on to ROUTE LIST.
$!-
