$!
$! Filesystem.com - File helpers (Laravel's File facade).
$!
$! Usage:  FILE EXISTS result-symbol filespec
$!         FILE DELETE filespec                 all versions, if any exist
$!
$! EXISTS stores the full specification of the first match (or "") in the
$! GLOBAL result-symbol:
$!
$!      $       file exists lv_found "LARAVEL$APP:[STORAGE.FRAMEWORK]DOWN."
$!      $       if lv_found .nes. "" then ...
$!
$! Why not just F$SEARCH?  Called twice in a row with the same file name,
$! F$SEARCH returns the file and then "" (the search stream continues and
$! finds no more files).  A check that is repeated, once per request, would
$! see the file only every other time.  EXISTS reads its own search stream
$! to the end, so the next search starts afresh.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       lv_fs_context = 7731
$       lv_fs_action = f$edit(p1, "UPCASE,TRIM")
$       if lv_fs_action .eqs. "EXISTS"
$       then
$           lv_fs_spec = p3
$           gosub find
$           'p2' == lv_fs_found
$           goto exit
$       endif
$       if lv_fs_action .eqs. "DELETE"
$       then
$           lv_fs_spec = p2
$           gosub find
$           if lv_fs_found .nes. ""
$           then
$               delete/nolog 'lv_fs_spec';*
$           endif
$           goto exit
$       endif
$       write sys$error "%LARAVEL-E-BADACTION, unknown FILE action: ", p1
$       status = %X10000002
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: first match of lv_fs_spec in lv_fs_found, then
$! drain the search stream.
$! -------------------------------------------------------------------------
$find:
$       lv_fs_found = f$search(lv_fs_spec, lv_fs_context)
$       lv_fs_next = lv_fs_found
$drain_loop:
$       if lv_fs_next .eqs. ""
$       then
$           return
$       endif
$       lv_fs_next = f$search(lv_fs_spec, lv_fs_context)
$       goto drain_loop
$!
$!+
$! Description:   File existence checks that are safe to repeat.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
