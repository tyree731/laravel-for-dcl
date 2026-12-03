$!
$! Logger.com - Write to the application log (Laravel's Log facade).
$!
$! Usage:  LOGGER [level] message [/CHANNEL=name]
$!
$!      $       logger info "User registered"
$!      $       logger "Defaults to the info level"
$!      $       logger error "Payment failed" /channel=stderr
$!
$! Levels (RFC 5424): DEBUG INFO NOTICE WARNING ERROR CRITICAL ALERT
$! EMERGENCY.  Messages below config logging.level are discarded.
$!
$! Channels (config logging.default, or /CHANNEL):
$!      SINGLE  LARAVEL$APP:[STORAGE.LOGS]LARAVEL.LOG
$!      DAILY   LARAVEL$APP:[STORAGE.LOGS]LARAVEL-yyyy-mm-dd.LOG
$!      STDERR  SYS$ERROR
$!      NULL    discard
$!
$! Each record looks like Laravel's:
$!      [2026-12-03 14:21:05] local.INFO: User registered
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       lv_levels = "/DEBUG/INFO/NOTICE/WARNING/ERROR/CRITICAL/ALERT/EMERGENCY/"
$       lv_argv = p1 + lv_us + p2 + lv_us + p3 + lv_us + p4 + lv_us + -
                  p5 + lv_us + p6 + lv_us + p7 + lv_us + p8
$       lv_argn = 0
$       lv_argq = ""
$       @laravel$illuminate:args
$       lv_level = f$edit(lv_arg_1, "UPCASE")
$       lv_message = lv_arg_2
$       if lv_level .eqs. "" .or. -
           f$locate("/" + lv_level + "/", lv_levels) .ge. f$length(lv_levels)
$       then
$           lv_level = "INFO"
$           lv_message = lv_arg_1
$       endif
$       lv_channel = ""
$       if f$type(lv_q_channel) .nes. ""
$       then
$           lv_channel = lv_q_channel
$       endif
$       if lv_channel .eqs. ""
$       then
$           config get lv_log_channel logging.default "single"
$           lv_channel = lv_log_channel
$       endif
$       lv_channel = f$edit(lv_channel, "UPCASE")
$!
$! Discard messages below the configured minimum level.
$!
$       config get lv_log_minimum logging.level "debug"
$       lv_minimum = f$edit(lv_log_minimum, "UPCASE")
$       if f$locate("/" + lv_level + "/", lv_levels) .lt. -
           f$locate("/" + lv_minimum + "/", lv_levels)
$       then
$           goto exit
$       endif
$       config get lv_log_env app.env "production"
$       lv_now = f$cvtime(, "COMPARISON")
$       lv_record = "[" + f$extract(0, 19, lv_now) + "] " + lv_log_env + -
                    "." + lv_level + ": " + lv_message
$       if lv_channel .eqs. "NULL"
$       then
$           goto exit
$       endif
$       if lv_channel .eqs. "STDERR"
$       then
$           write sys$error lv_record
$           goto exit
$       endif
$       lv_file = "LARAVEL$APP:[STORAGE.LOGS]LARAVEL.LOG"
$       if lv_channel .eqs. "DAILY"
$       then
$           lv_file = "LARAVEL$APP:[STORAGE.LOGS]LARAVEL-" + -
                      f$extract(0, 10, lv_now) + ".LOG"
$       endif
$       open/append/error=append_failed lv_log_file 'lv_file'
$       write lv_log_file lv_record
$       close lv_log_file
$       goto exit
$append_failed:
$       write sys$error lv_record
$exit:
$       @laravel$illuminate:args restore
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Appends leveled records to the application log.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
