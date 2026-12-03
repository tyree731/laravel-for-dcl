$!
$! KEY_GENERATE.COM - ARTISAN KEY:GENERATE
$!
$! Usage:  ARTISAN KEY:GENERATE [/SHOW]
$!
$! Generates a random key and stores it as APP_KEY in the .ENV file (a new
$! version of the file, so the previous key remains in the old version).
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       str random lv_key 64
$       app_key = "base16:" + lv_key
$       if f$type(lv_q_show) .nes. ""
$       then
$           write sys$output app_key
$           goto exit
$       endif
$       env_file = "LARAVEL$APP:[000000].ENV"
$       file exists lv_found 'env_file'
$       if lv_found .eqs. ""
$       then
$           component error "No .ENV file; copy .env.example to .env first."
$           status = %X10000002
$           goto exit
$       endif
$       open/read in 'env_file'
$       lines = ""
$       replaced = 0
$read_loop:
$       read/end_of_file=end_read_loop in line
$       if f$extract(0, 8, f$edit(line, "UPCASE")) .eqs. "APP_KEY="
$       then
$           line = "APP_KEY=" + app_key
$           replaced = 1
$       endif
$       lines = lines + line + lv_rs
$       goto read_loop
$end_read_loop:
$       close in
$       if .not. replaced
$       then
$           lines = lines + "APP_KEY=" + app_key + lv_rs
$       endif
$       open/write out 'env_file'
$       i = 0
$write_loop:
$       line = f$element(i, lv_rs, lines)
$       i = i + 1
$       if line .eqs. lv_rs
$       then
$           goto end_write_loop
$       endif
$       if line .nes. "" .or. f$element(i, lv_rs, lines) .nes. lv_rs
$       then
$           write out line
$       endif
$       goto write_loop
$end_write_loop:
$       close out
$       purge/nolog 'env_file'
$       component info "Application key set successfully."
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Set the application key
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
