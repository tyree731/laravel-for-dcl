$!
$! ABOUT.COM - ARTISAN ABOUT
$!
$! Usage:  ARTISAN ABOUT
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       config get lv_app_name app.name "Laravel"
$       config get lv_app_env app.env "production"
$       config get lv_app_debug app.debug "false"
$       config get lv_app_url app.url "http://localhost"
$       config get lv_log_channel logging.default "single"
$       config get lv_db_connection database.default "rms"
$       debug = "OFF"
$       if lv_app_debug
$       then
$           debug = "ENABLED"
$       endif
$       config_cache = "NOT CACHED"
$       file exists lv_found "LARAVEL$APP:[BOOTSTRAP.CACHE]CONFIG.COM"
$       if lv_found .nes. ""
$       then
$           config_cache = "CACHED"
$       endif
$       route_cache = "NOT CACHED"
$       file exists lv_found "LARAVEL$APP:[BOOTSTRAP.CACHE]ROUTES.COM"
$       if lv_found .nes. ""
$       then
$           route_cache = "CACHED"
$       endif
$       maintenance = "OFF"
$       file exists lv_found "LARAVEL$APP:[STORAGE.FRAMEWORK]DOWN."
$       if lv_found .nes. ""
$       then
$           maintenance = "ON"
$       endif
$       os_name = f$edit(f$getsyi("NODE_SWTYPE") + " " + f$getsyi("VERSION"), "COMPRESS,TRIM")
$       architecture = f$getsyi("ARCH_NAME")
$       node = f$getsyi("NODENAME")
$       app_path = f$trnlnm("LARAVEL$APP")
$       framework_path = f$trnlnm("LARAVEL$FRAMEWORK")
$       write sys$output ""
$       write sys$output "  Environment"
$       component two_column "Application Name" "''lv_app_name'"
$       component two_column "Laravel for DCL Version" "''lv_version'"
$       component two_column "Operating System" "''os_name'"
$       component two_column "Architecture" "''architecture'"
$       component two_column "Node" "''node'"
$       component two_column "Environment" "''lv_app_env'"
$       component two_column "Debug Mode" "''debug'"
$       component two_column "URL" "''lv_app_url'"
$       component two_column "Maintenance Mode" "''maintenance'"
$       write sys$output ""
$       write sys$output "  Cache"
$       component two_column "Config" "''config_cache'"
$       component two_column "Routes" "''route_cache'"
$       write sys$output ""
$       write sys$output "  Drivers"
$       component two_column "Database" "''lv_db_connection'"
$       component two_column "Logs" "''lv_log_channel'"
$       component two_column "Web server" "TCP/IP Services auxiliary server"
$       write sys$output ""
$       write sys$output "  Paths"
$       component two_column "Application" "''app_path'"
$       component two_column "Framework" "''framework_path'"
$       write sys$output ""
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Display basic information about your application
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
