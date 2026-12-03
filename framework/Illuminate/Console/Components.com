$!
$! Components.com - Console output in Artisan's style.
$!
$! Usage:  @LARAVEL$ILLUMINATE:COMPONENTS INFO|WARN|ERROR text
$!         @LARAVEL$ILLUMINATE:COMPONENTS TWO_COLUMN left right
$!         @LARAVEL$ILLUMINATE:COMPONENTS TASK text result
$!         @LARAVEL$ILLUMINATE:COMPONENTS LINE [text]
$!
$!      INFO        "   INFO  text" with blank lines around it
$!      TWO_COLUMN  "  left ..................................... right"
$!      TASK        "  text ...................................... DONE"
$!
$! Commands reach it through the global symbol COMPONENT, defined by the
$! console kernel:  $ component info "Routes cached successfully."
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       lv_cm_width = 78
$       lv_cm_kind = f$edit(p1, "UPCASE,TRIM")
$       if lv_cm_kind .eqs. "INFO" .or. lv_cm_kind .eqs. "WARN" .or. -
           lv_cm_kind .eqs. "ERROR"
$       then
$           write sys$output ""
$           write sys$output f$fao("   !5AS  !AS", lv_cm_kind, p2)
$           write sys$output ""
$           goto exit
$       endif
$       if lv_cm_kind .eqs. "TWO_COLUMN" .or. lv_cm_kind .eqs. "TASK"
$       then
$           lv_cm_dots = lv_cm_width - 4 - f$length(p2) - f$length(p3)
$           if lv_cm_dots .lt. 2
$           then
$               lv_cm_dots = 2
$           endif
$           write sys$output f$fao("  !AS !#*. !AS", p2, lv_cm_dots, p3)
$           goto exit
$       endif
$       if lv_cm_kind .eqs. "LINE"
$       then
$           write sys$output p2
$           goto exit
$       endif
$       write sys$error "%LARAVEL-E-BADACTION, unknown component: ", p1
$       status = %X10000002
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Artisan-style console output components.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
