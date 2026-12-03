$!
$! Application.com - Boot and configure a Laravel for DCL application.
$!
$! Usage:  APPLICATION CONFIGURE framework-root
$!         APPLICATION WITH_ROUTING [/WEB=file] [/API=file] [/COMMANDS=file]
$!                                  [/HEALTH=uri]
$!         APPLICATION WITH_MIDDLEWARE [/APPEND=(m,...)] [/PREPEND=(m,...)]
$!                                     [/ALIAS=(alias=middleware,...)]
$!         APPLICATION TERMINATE
$!
$! An application's BOOTSTRAP/APP.COM defines LARAVEL$APP, finds the
$! framework and then calls CONFIGURE, which:
$!
$!   1. defines the framework's logical names (process table):
$!        LARAVEL$FRAMEWORK    rooted, concealed framework directory
$!        LARAVEL$ILLUMINATE   search list of the framework components
$!        LARAVEL$VIEWS        application views, then framework views
$!        LARAVEL$MIDDLEWARE   application middleware, then framework's
$!        LARAVEL$COMMANDS     application commands, then framework's
$!   2. defines the framework constants and the helper "verbs" (ROUTE,
$!      VIEW, RESPONSE, REDIRECT, ABORT, REQUEST, CONFIG, ENV, LOGGER, STR,
$!      FILE, VALIDATE, MODEL, SCHEMA) as global symbols;
$!   3. loads the .ENV file and the configuration.
$!
$! The WITH_ calls mirror Laravel 11's fluent Application::configure():
$!
$!      $       application with_routing /web=web /health="/up"
$!      $       application with_middleware /alias=(auth=authenticate)
$!
$! TERMINATE removes everything CONFIGURE defined, so that ARTISAN leaves an
$! interactive session exactly as it found it.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       lv_action = f$edit(p1, "UPCASE,TRIM")
$       lv_actions = "/CONFIGURE/WITH_ROUTING/WITH_MIDDLEWARE/TERMINATE/"
$       if lv_action .eqs. "" .or. -
           f$locate("/" + lv_action + "/", lv_actions) .ge. f$length(lv_actions)
$       then
$           write sys$error "%LARAVEL-E-BADACTION, unknown APPLICATION action: ", p1
$           status = %X10000002
$           goto exit
$       endif
$       gosub 'lv_action'
$exit:
$       if f$trnlnm("LARAVEL$ILLUMINATE") .nes. ""
$       then
$           @laravel$illuminate:args restore
$       endif
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! CONFIGURE: logical names, constants, helpers, environment, config.
$! -------------------------------------------------------------------------
$CONFIGURE:
$       lv_root = p2
$       if lv_root .eqs. ""
$       then
$           write sys$error "%LARAVEL-F-NOROOT, framework root not given"
$           status = %X10000004
$           return
$       endif
$!
$!      Remember a process-wide LARAVEL$FRAMEWORK that was there before us
$!      (a developer's own definition), so that TERMINATE puts it back
$!      rather than deleting it.
$!
$       lv_framework_before == f$trnlnm("LARAVEL$FRAMEWORK", "LNM$PROCESS")
$       define/process/nolog/translation=concealed laravel$framework 'lv_root'
$       define/process/nolog laravel$illuminate -
            laravel$framework:[illuminate.foundation], -
            laravel$framework:[illuminate.http], -
            laravel$framework:[illuminate.routing], -
            laravel$framework:[illuminate.view], -
            laravel$framework:[illuminate.config], -
            laravel$framework:[illuminate.support], -
            laravel$framework:[illuminate.log], -
            laravel$framework:[illuminate.validation], -
            laravel$framework:[illuminate.database], -
            laravel$framework:[illuminate.testing], -
            laravel$framework:[illuminate.console]
$!
$!      LARAVEL$VIEWS is a search list of ROOTED directories, so that a
$!      view in a subdirectory is LARAVEL$VIEWS:[USERS]SHOW.BLADE.  Rooted
$!      logical names must translate to physical directories.
$!
$       lv_app_root = f$trnlnm("LARAVEL$APP") - ".]"
$       lv_fw_root = lv_root - ".]"
$       define/process/nolog/translation=concealed laravel$views -
            'lv_app_root'.RESOURCES.VIEWS.], -
            'lv_fw_root'.RESOURCES.VIEWS.]
$       define/process/nolog laravel$middleware -
            laravel$app:[app.http.middleware], -
            laravel$framework:[illuminate.http.middleware]
$       define/process/nolog laravel$commands -
            laravel$app:[app.console.commands], -
            laravel$framework:[illuminate.console.commands]
$!
$!      Constants.  Non-printing characters are built from their codes.
$!
$       lv_version == "0.0.1"
$       lv_framework_name == "Laravel for DCL"
$       lv_us == " "
$       lv_us[0,8] == 31
$       lv_rs == " "
$       lv_rs[0,8] == 30
$       lv_tab == " "
$       lv_tab[0,8] == 9
$       lv_lf == " "
$       lv_lf[0,8] == 10
$       lv_req_source == "NETWORK"
$       lv_s_success == 1
$       lv_s_halt == %X10000802
$       lv_s_failure == %X10000812
$       lv_q_list == ""
$       if f$type(lv_mw_global) .eqs. ""
$       then
$           lv_mw_global == "TrimStrings"
$       endif
$       lv_app_routes == ""
$       lv_app_health == ""
$       lv_app_commands == ""
$       lv_route_count == 0
$!
$!      Helper verbs (Laravel's helper functions and facades).
$!
$       route       :== @laravel$illuminate:router
$       view        :== @laravel$illuminate:ViewFactory
$       response    :== @laravel$illuminate:response
$       redirect    :== @laravel$illuminate:response redirect
$       abort       :== @laravel$illuminate:response abort
$       request     :== @laravel$illuminate:request
$       config      :== @laravel$illuminate:repository
$       env         :== @laravel$illuminate:env get
$       logger      :== @laravel$illuminate:logger
$       str         :== @laravel$illuminate:str
$       file        :== @laravel$illuminate:filesystem
$       validate    :== @laravel$illuminate:validator
$       model       :== @laravel$illuminate:model
$       schema      :== @laravel$illuminate:schema
$       application :== @laravel$illuminate:application
$!
$       @laravel$illuminate:env load
$       config load
$       return
$!
$! -------------------------------------------------------------------------
$! WITH_ROUTING: remember the route files and the health-check URI.
$! -------------------------------------------------------------------------
$WITH_ROUTING:
$       gosub parse_args
$       lv_files = ""
$       lv_names = "WEB,API"
$       lv_i = 0
$routing_loop:
$       lv_name = f$element(lv_i, ",", lv_names)
$       lv_i = lv_i + 1
$       if lv_name .eqs. ","
$       then
$           goto end_routing_loop
$       endif
$       if f$type(lv_q_'lv_name') .nes. ""
$       then
$           lv_files = lv_files + lv_name + "=" + lv_q_'lv_name' + ","
$       endif
$       goto routing_loop
$end_routing_loop:
$       lv_app_routes == lv_files
$       if f$type(lv_q_health) .nes. ""
$       then
$           lv_app_health == lv_q_health
$       endif
$       if f$type(lv_q_commands) .nes. ""
$       then
$           lv_app_commands == lv_q_commands
$       endif
$       return
$!
$! -------------------------------------------------------------------------
$! WITH_MIDDLEWARE: global middleware stack and aliases.
$! -------------------------------------------------------------------------
$WITH_MIDDLEWARE:
$       gosub parse_args
$       if f$type(lv_q_prepend) .nes. ""
$       then
$           lv_mw_global == lv_q_prepend + "," + lv_mw_global
$       endif
$       if f$type(lv_q_append) .nes. ""
$       then
$           lv_mw_global == lv_mw_global + "," + lv_q_append
$       endif
$       lv_aliases = ""
$       if f$type(lv_q_alias) .nes. ""
$       then
$           lv_aliases = lv_q_alias
$       endif
$       lv_i = 0
$alias_loop:
$       lv_pair = f$element(lv_i, ",", lv_aliases)
$       lv_i = lv_i + 1
$       if lv_pair .eqs. "," .or. lv_pair .eqs. ""
$       then
$           return
$       endif
$       lv_alias = f$edit(f$element(0, "=", lv_pair), "UPCASE,COLLAPSE")
$       lv_mw_alias_'lv_alias' == f$element(1, "=", lv_pair)
$       goto alias_loop
$!
$! -------------------------------------------------------------------------
$! TERMINATE: delete the framework's symbols and logical names.
$! -------------------------------------------------------------------------
$TERMINATE:
$       lv_restore_framework = ""
$       if f$type(lv_framework_before) .nes. ""
$       then
$           lv_restore_framework = lv_framework_before
$       endif
$       lv_temp = "SYS$SCRATCH:LARAVEL_" + f$unique() + ".TMP"
$!
$!      SHOW SYMBOL is a DCL command, not an image, so a /USER_MODE
$!      redirection would not apply: redirect SYS$OUTPUT for the process
$!      and put it back at once.
$!
$       define/process/nolog sys$output 'lv_temp'
$       show symbol/global lv_*
$       deassign/process sys$output
$       open/read/error=end_terminate lv_app_symbols 'lv_temp'
$symbol_loop:
$       read/end_of_file=end_symbol_loop lv_app_symbols lv_line
$       lv_line = f$edit(lv_line, "TRIM")
$       lv_name = f$element(0, " ", lv_line)
$       if f$extract(0, 3, lv_name) .eqs. "LV_"
$       then
$           delete/symbol/global 'lv_name'
$       endif
$       goto symbol_loop
$end_symbol_loop:
$       close lv_app_symbols
$       delete/nolog 'lv_temp';*
$end_terminate:
$       lv_helpers = "ROUTE,VIEW,RESPONSE,REDIRECT,ABORT,REQUEST,CONFIG," + -
                     "ENV,LOGGER,STR,FILE,VALIDATE,MODEL,SCHEMA,APPLICATION," + -
                     "CONSOLE,COMPONENT,TEST,ASSERT"
$       lv_i = 0
$helper_loop:
$       lv_name = f$element(lv_i, ",", lv_helpers)
$       lv_i = lv_i + 1
$       if lv_name .eqs. ","
$       then
$           goto end_helper_loop
$       endif
$       if f$type('lv_name') .nes. ""
$       then
$           delete/symbol/global 'lv_name'
$       endif
$       goto helper_loop
$end_helper_loop:
$       lv_names = "LARAVEL$COMMANDS,LARAVEL$MIDDLEWARE,LARAVEL$VIEWS," + -
                   "LARAVEL$ILLUMINATE,LARAVEL$FRAMEWORK,LARAVEL$APP"
$       lv_i = 0
$logical_loop:
$       lv_name = f$element(lv_i, ",", lv_names)
$       lv_i = lv_i + 1
$       if lv_name .eqs. ","
$       then
$           return
$       endif
$       if f$trnlnm(lv_name, "LNM$PROCESS") .nes. ""
$       then
$           deassign/process 'lv_name'
$       endif
$       if lv_name .eqs. "LARAVEL$FRAMEWORK" .and. lv_restore_framework .nes. ""
$       then
$           define/process/nolog/translation=concealed laravel$framework -
                'lv_restore_framework'
$       endif
$       goto logical_loop
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: parse the qualifiers of a WITH_ call.
$! -------------------------------------------------------------------------
$parse_args:
$       lv_argv = p1 + lv_us + p2 + lv_us + p3 + lv_us + p4 + lv_us + -
                  p5 + lv_us + p6 + lv_us + p7 + lv_us + p8
$       lv_argn = 1
$       lv_argq = ""
$       @laravel$illuminate:args
$       return
$!
$!+
$! Description:   Application bootstrapper and fluent configuration.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
