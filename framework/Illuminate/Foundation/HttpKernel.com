$!
$! HttpKernel.com - Handle one HTTP request, start to finish.
$!
$! Usage:  @LARAVEL$ILLUMINATE:HttpKernel
$!
$! PUBLIC/INDEX.COM runs this in the network process that the TCP/IP
$! auxiliary server creates for each connection (see ARTISAN SERVE).  The
$! client is on SYS$NET.  Tests set LV_REQ_SOURCE to "SIMULATED" and supply
$! the request in LV_SIM_ symbols instead (see TestCase.com).
$!
$! The lifecycle follows Laravel's:
$!   1. capture the request
$!   2. maintenance mode (ARTISAN DOWN) answers 503
$!   3. the health route (/up by default) answers 200
$!   4. load the routes, dispatch through middleware to the action
$!   5. an unexpected failure becomes a 500 page, with details when
$!      config app.debug is true, and is logged
$!   6. send the response and clean up
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       lv_hk_started = f$cvtime(, "COMPARISON")
$       if lv_req_source .nes. "SIMULATED"
$       then
$           open/read/write/error=no_client lv_net sys$net
$       endif
$       response begin
$       request capture
$       if .not. $status
$       then
$           goto finish
$       endif
$!
$! Maintenance mode and the health route.
$!
$       file exists lv_hk_down "LARAVEL$APP:[STORAGE.FRAMEWORK]DOWN."
$       if lv_hk_down .nes. ""
$       then
$           set noon
$           abort 503 "Service Unavailable"
$           set on
$           goto send
$       endif
$       if lv_app_health .nes. "" .and. lv_req_path .eqs. lv_app_health
$       then
$           response make "<!DOCTYPE html><html><body><h1>Application up</h1>" + -
                "</body></html>"
$           goto send
$       endif
$!
$! Dispatch.  SET NOON: an error status from the route is how ABORT (and
$! any failure) unwinds to here.
$!
$       if lv_route_count .eq. 0
$       then
$           route load
$       endif
$       set noon
$       route dispatch
$       lv_hk_status = $status
$       set on
$       if .not. lv_hk_status .and. .not. lv_resp_ready
$       then
$           gosub report_exception
$       endif
$send:
$       response send
$       gosub access_log
$finish:
$       @laravel$illuminate:ViewFactory cleanup
$       response finish
$       if f$trnlnm("LV_NET") .nes. ""
$       then
$           close lv_net
$       endif
$       goto exit
$no_client:
$       write sys$error "%LARAVEL-F-NOCLIENT, cannot open SYS$NET"
$       status = %X10000004
$       goto exit
$fail:
$       status = $status
$       if f$trnlnm("LV_NET") .nes. ""
$       then
$           close lv_net
$       endif
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: log the failure and answer 500.
$! -------------------------------------------------------------------------
$report_exception:
$       lv_hk_message = f$message(lv_hk_status)
$       logger error "''lv_req_method' ''lv_req_path': ''lv_hk_message'"
$       config get lv_hk_debug app.debug "false"
$       set noon
$       if lv_hk_debug
$       then
$           abort 500 "''lv_hk_message'"
$       else
$           abort 500
$       endif
$       set on
$       return
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: one access-log line on SYS$OUTPUT, which the TCP/IP
$! service writes to its run log.
$! -------------------------------------------------------------------------
$access_log:
$       if lv_req_source .eqs. "SIMULATED"
$       then
$           return
$       endif
$       write sys$output f$fao("!AS !6AS !AS !UL", -
            f$extract(0, 19, lv_hk_started), lv_req_method, lv_req_path, -
            lv_resp_status)
$       return
$!
$!+
$! Description:   The HTTP kernel: one request through the application.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
