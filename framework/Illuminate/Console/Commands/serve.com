$!
$! SERVE.COM - ARTISAN SERVE
$!
$! Usage:  ARTISAN SERVE [/PORT=n] [/LIMIT=n]       (--port=n also works)
$!
$! Defines and enables a TCP/IP service, as on any OpenVMS system:
$!
$!     TCPIP SET SERVICE LARAVEL /PORT=n /PROTOCOL=TCP /PROCESS=LARAVEL
$!           /FILE=LARAVEL$APP:[PUBLIC]INDEX.COM /USER=you /LIMIT=n
$!     TCPIP ENABLE SERVICE LARAVEL
$!
$! The TCP/IP auxiliary server then creates a network process per
$! connection, which runs PUBLIC/INDEX.COM with the client on SYS$NET.
$! SERVE waits, echoing the requests from the service's run log, until
$! Ctrl/Y (Ctrl-C), then disables and removes the service.
$!
$! On OpenVMS, defining a service needs the OPER, SYSPRV or BYPASS
$! privilege; see AAAREADME.TXT for running the service permanently.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       port = ""
$       if f$type(lv_q_port) .nes. ""
$       then
$           port = lv_q_port
$       endif
$       if port .eqs. ""
$       then
$           config get lv_app_port app.port "8000"
$           port = lv_app_port
$       endif
$       limit = "4"
$       if f$type(lv_q_limit) .nes. ""
$       then
$           limit = lv_q_limit
$       endif
$       service = "LARAVEL"
$       user = f$edit(f$getjpi("", "USERNAME"), "TRIM")
$       front = f$search("LARAVEL$APP:[PUBLIC]INDEX.COM", 7)
$       drained = f$search("LARAVEL$APP:[PUBLIC]INDEX.COM", 7)
$       run_log = "SYS$LOGIN:" + service + "_RUN.LOG"
$!
$! Remove a service left over from an earlier run, then define ours.
$!
$       set noon
$       define/process/nolog sys$output nla0:
$       define/process/nolog sys$error nla0:
$       tcpip set noservice 'service'
$       deassign/process sys$error
$       deassign/process sys$output
$       set on
$       tcpip set service 'service' /port='port' /protocol=tcp -
            /file='front' /user='user' /process='service' /limit='limit'
$!
$!      Start a fresh run log, so only this server's requests are shown.
$!
$       file delete 'run_log'
$       tcpip enable service 'service'
$       config get lv_app_name app.name "Laravel"
$       component info "Server running on [http://localhost:''port']."
$       write sys$output "  Press Ctrl/Y (Ctrl-C) to stop the server"
$       write sys$output ""
$!
$! Echo the access log written by the network processes.
$!
$       on control_y then goto stop
$       shown = 0
$       shown_file = ""
$wait_loop:
$       wait 00:00:01
$       log_file = f$search(run_log, 8)
$       drained = f$search(run_log, 8)
$       if log_file .eqs. ""
$       then
$           goto wait_loop
$       endif
$       if log_file .nes. shown_file
$       then
$           shown = 0
$           shown_file = log_file
$       endif
$       line_number = 0
$       open/read/share=write/error=wait_loop log 'log_file'
$log_loop:
$       read/end_of_file=end_log_loop log line
$       line_number = line_number + 1
$       if line_number .gt. shown
$       then
$           write sys$output "  ", line
$           shown = line_number
$       endif
$       goto log_loop
$end_log_loop:
$       close log
$       goto wait_loop
$stop:
$       set noon
$       tcpip disable service 'service'
$       tcpip set noservice 'service'
$       set on
$       write sys$output ""
$       component info "Server stopped."
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Serve the application with TCP/IP Services
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
