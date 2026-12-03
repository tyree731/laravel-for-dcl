$!
$! TrimStrings.com - Middleware: trim spaces from the request input.
$!
$! Usage:  global middleware (on by default, as in Laravel); the router
$!         calls it with P1 = HANDLE before the route's action, and
$!         P1 = AFTER once the response is made.
$!
$! Every input value (LV_REQ_IN_<name>) loses its leading and trailing
$! spaces and tabs, so "  Ada " arrives as "Ada".  An input that is only
$! spaces becomes "", which REQUIRED then rejects, as Laravel's
$! ConvertEmptyStringsToNull would make it.  The input named "password",
$! and any named in the global symbol LV_TRIM_EXCEPT ("a,b"), are kept
$! as they were sent.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       if f$edit(p1, "UPCASE") .nes. "HANDLE"
$       then
$           goto exit
$       endif
$       lv_ts_except = ",PASSWORD,PASSWORD_CONFIRMATION,"
$       if f$type(lv_trim_except) .nes. ""
$       then
$           lv_ts_except = lv_ts_except + f$edit(lv_trim_except, "UPCASE") + ","
$       endif
$       lv_ts_i = 0
$input_loop:
$       lv_ts_name = f$element(lv_ts_i, ",", lv_req_inputs)
$       lv_ts_i = lv_ts_i + 1
$       if lv_ts_name .eqs. "," .or. lv_ts_name .eqs. ""
$       then
$           goto exit
$       endif
$       if f$locate("," + lv_ts_name + ",", lv_ts_except) .lt. -
           f$length(lv_ts_except)
$       then
$           goto input_loop
$       endif
$       lv_req_in_'lv_ts_name' == f$edit(lv_req_in_'lv_ts_name', "TRIM")
$       goto input_loop
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Global middleware that trims request input.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
