$!
$! VIEW_CACHE.COM - ARTISAN VIEW:CACHE
$!
$! Usage:  ARTISAN VIEW:CACHE
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       lv_vc_count = 0
$       lv_vc_views = ""
$find_loop:
$       lv_vc_file = f$search("LARAVEL$APP:[RESOURCES.VIEWS...]*.BLADE", 6)
$       if lv_vc_file .eqs. ""
$       then
$           goto end_find_loop
$       endif
$       lv_vc_views = lv_vc_views + lv_vc_file + ","
$       goto find_loop
$end_find_loop:
$       lv_vc_i = 0
$compile_loop:
$       lv_vc_file = f$element(lv_vc_i, ",", lv_vc_views)
$       lv_vc_i = lv_vc_i + 1
$       if lv_vc_file .eqs. "," .or. lv_vc_file .eqs. ""
$       then
$           goto end_compile_loop
$       endif
$!
$!      DKA0:[APP.RESOURCES.VIEWS.USERS]SHOW.BLADE;1 -> users.show
$!
$!
$!      F$SEARCH answers through the concealed root, so the directory is
$!      [RESOURCES.VIEWS] or [RESOURCES.VIEWS.USERS]: keep what follows.
$!
$       lv_vc_directory = f$edit(f$parse(lv_vc_file, , , "DIRECTORY"), "UPCASE")
$       lv_vc_directory = lv_vc_directory - "[RESOURCES.VIEWS" - "]"
$       if f$extract(0, 1, lv_vc_directory) .eqs. "."
$       then
$           lv_vc_directory = f$extract(1, 999, lv_vc_directory)
$       endif
$       lv_vc_name = f$parse(lv_vc_file, , , "NAME")
$       if lv_vc_directory .nes. "" .and. lv_vc_directory .nes. "000000"
$       then
$           lv_vc_name = lv_vc_directory + "." + lv_vc_name
$       endif
$       lv_vc_name = f$edit(lv_vc_name, "LOWERCASE")
$       @laravel$illuminate:ViewFactory compile 'lv_vc_name'
$       lv_vc_count = lv_vc_count + 1
$       goto compile_loop
$end_compile_loop:
$       component info "Blade templates cached successfully (''lv_vc_count')."
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Compile all of the application's Blade templates
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
