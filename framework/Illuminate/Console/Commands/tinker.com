$!
$! TINKER.COM - ARTISAN TINKER
$!
$! Usage:  ARTISAN TINKER
$!
$! A command loop with the application booted: every helper (ROUTE, MODEL,
$! CONFIG, VIEW, ...) is defined, so you can try them out:
$!
$!     > model all users User
$!     > show symbol users_count
$!     > config get name app.name
$!     > write sys$output name
$!
$! EXIT or Ctrl/Z leaves.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       write sys$output lv_framework_name, " ", lv_version, " tinker.  EXIT or Ctrl/Z to leave."
$       on control_y then goto end_command_loop
$command_loop:
$       read/end_of_file=end_command_loop/prompt="> " sys$command lv_tk_command
$       lv_tk_command = f$edit(lv_tk_command, "TRIM")
$       if lv_tk_command .eqs. ""
$       then
$           goto command_loop
$       endif
$       lv_tk_verb = f$edit(f$element(0, " ", lv_tk_command), "UPCASE")
$       if lv_tk_verb .eqs. "EXIT" .or. lv_tk_verb .eqs. "QUIT"
$       then
$           goto end_command_loop
$       endif
$       set noon
$       'lv_tk_command'
$       set on
$       goto command_loop
$end_command_loop:
$       write sys$output ""
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Interact with your application
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
