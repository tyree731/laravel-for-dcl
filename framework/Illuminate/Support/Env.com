$!
$! Env.com - Environment file loader and the ENV helper.
$!
$! Usage:  ENV LOAD [filespec]
$!         ENV GET result-symbol KEY [default]      (the "env" helper)
$!
$! LOAD reads the application's .ENV file (LARAVEL$APP:[000000].ENV by
$! default).  Each "KEY=value" line becomes the global symbol LV_ENV_KEY;
$! blank lines and lines starting with "#" are ignored and matching quotes
$! around a value are removed.  LV_ENV_LIST holds the comma list of keys.
$!
$! GET follows Laravel's env(): a logical name of the same name wins (the
$! VMS equivalent of a real environment variable), then the .ENV value,
$! then the default.  The result goes to the GLOBAL symbol result-symbol.
$!
$!      $       env debug APP_DEBUG "false"
$!      $       if debug then ...
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       lv_action = f$edit(p1, "UPCASE,TRIM")
$       if lv_action .eqs. "LOAD"
$       then
$           gosub load
$           goto exit
$       endif
$       if lv_action .eqs. "GET"
$       then
$           gosub get
$           goto exit
$       endif
$       write sys$error "%LARAVEL-E-BADACTION, ENV LOAD or ENV GET expected"
$       status = %X10000002
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! LOAD: read the .ENV file into LV_ENV_ globals.
$! -------------------------------------------------------------------------
$load:
$       lv_file = p2
$       if lv_file .eqs. ""
$       then
$           lv_file = "LARAVEL$APP:[000000].ENV"
$       endif
$       if f$type(lv_env_list) .eqs. ""
$       then
$           lv_env_list == ""
$       endif
$       @laravel$illuminate:filesystem exists lv_env_found 'lv_file'
$       if lv_env_found .eqs. ""
$       then
$           return
$       endif
$       open/read/error=open_failed lv_env_file 'lv_file'
$read_loop:
$       read/end_of_file=end_read_loop lv_env_file lv_line
$       lv_line = f$edit(lv_line, "TRIM")
$       if lv_line .eqs. "" .or. f$extract(0, 1, lv_line) .eqs. "#"
$       then
$           goto read_loop
$       endif
$       lv_eq = f$locate("=", lv_line)
$       if lv_eq .ge. f$length(lv_line)
$       then
$           goto read_loop
$       endif
$       lv_key = f$edit(f$extract(0, lv_eq, lv_line), "UPCASE,TRIM")
$       if f$extract(0, 7, lv_key) .eqs. "EXPORT "
$       then
$           lv_key = f$extract(7, 999, lv_key)
$       endif
$       lv_key = f$edit(lv_key, "COLLAPSE")
$       lv_value = f$edit(f$extract(lv_eq + 1, f$length(lv_line), lv_line), -
                          "TRIM")
$       lv_quote = f$extract(0, 1, lv_value)
$       lv_last = f$extract(f$length(lv_value), 1, " " + lv_value)
$       if (lv_quote .eqs. """" .or. lv_quote .eqs. "'") .and. -
           lv_last .eqs. lv_quote .and. f$length(lv_value) .ge. 2
$       then
$           lv_value = f$extract(1, f$length(lv_value) - 2, lv_value)
$       endif
$       if f$type(lv_env_'lv_key') .eqs. ""
$       then
$           if lv_env_list .eqs. ""
$           then
$               lv_env_list == lv_key
$           else
$               lv_env_list == lv_env_list + "," + lv_key
$           endif
$       endif
$       lv_env_'lv_key' == lv_value
$       goto read_loop
$end_read_loop:
$       close lv_env_file
$       return
$open_failed:
$       write sys$error "%LARAVEL-W-NOENV, cannot read ", lv_file
$       status = %X10000000
$       return
$!
$! -------------------------------------------------------------------------
$! GET: logical name, then .ENV value, then default.
$! -------------------------------------------------------------------------
$get:
$       lv_out = p2
$       lv_key = f$edit(p3, "UPCASE,COLLAPSE")
$       lv_value = p4
$       if f$type(lv_env_'lv_key') .nes. ""
$       then
$           lv_value = lv_env_'lv_key'
$       endif
$       if f$trnlnm(lv_key) .nes. ""
$       then
$           lv_value = f$trnlnm(lv_key)
$       endif
$       'lv_out' == lv_value
$       return
$!
$!+
$! Description:   Loads .ENV files and resolves environment values.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
