$!
$! Repository.com - The configuration repository (the "config" helper).
$!
$! Usage:  CONFIG SET key [value] [/ENV=NAME]
$!         CONFIG GET result-symbol key [default]
$!         CONFIG LOAD          run every LARAVEL$APP:[CONFIG]*.COM, or the
$!                              cached LARAVEL$APP:[BOOTSTRAP.CACHE]CONFIG.COM
$!         CONFIG SHOW [prefix] display the configuration
$!         CONFIG CACHE         write the configuration cache
$!         CONFIG CLEAR         delete the configuration cache
$!
$! Keys use Laravel's dot notation ("app.name").  A value set with /ENV=NAME
$! comes from the environment (see ENV.COM) and falls back to the value
$! given.  Configuration files are plain command procedures:
$!
$!      $       config set app.name  /env=APP_NAME  "Laravel"
$!      $       config set app.debug /env=APP_DEBUG "false"
$!
$! Values live in global symbols named LV_CFG_ followed by the key with "."
$! replaced by "$" (app.name is LV_CFG_APP$NAME); LV_CFG_KEYS lists keys.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       lv_cache = "LARAVEL$APP:[BOOTSTRAP.CACHE]CONFIG.COM"
$       lv_argv = p1 + lv_us + p2 + lv_us + p3 + lv_us + p4 + lv_us + -
                  p5 + lv_us + p6 + lv_us + p7 + lv_us + p8
$       lv_argn = 2
$       lv_argq = ""
$       @laravel$illuminate:args
$       lv_action = f$edit(lv_arg_1, "UPCASE")
$       lv_env_name = ""
$       if f$type(lv_q_env) .nes. ""
$       then
$           lv_env_name = lv_q_env
$       endif
$       if f$type(lv_cfg_keys) .eqs. ""
$       then
$           lv_cfg_keys == ""
$       endif
$       lv_actions = "/SET/GET/LOAD/SHOW/CACHE/CLEAR/"
$       if lv_action .eqs. "" .or. -
           f$locate("/" + lv_action + "/", lv_actions) .ge. f$length(lv_actions)
$       then
$           write sys$error "%LARAVEL-E-BADACTION, unknown CONFIG action: ", p1
$           status = %X10000002
$           goto exit
$       endif
$       gosub 'lv_action'
$exit:
$       @laravel$illuminate:args restore
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: turn lv_key into the symbol suffix lv_sym.
$! -------------------------------------------------------------------------
$key_to_symbol:
$       lv_sym = f$edit(lv_key, "UPCASE,COLLAPSE")
$dot_loop:
$       lv_dot = f$locate(".", lv_sym)
$       if lv_dot .ge. f$length(lv_sym)
$       then
$           return
$       endif
$       lv_sym[lv_dot, 1] := "$"
$       goto dot_loop
$!
$SET:
$       lv_key = f$edit(lv_arg_2, "LOWERCASE,COLLAPSE")
$       lv_value = lv_arg_3
$       if lv_env_name .nes. ""
$       then
$           env lv_cfg_env_value 'lv_env_name'
$           if lv_cfg_env_value .nes. ""
$           then
$               lv_value = lv_cfg_env_value
$           endif
$       endif
$       gosub key_to_symbol
$       if f$type(lv_cfg_'lv_sym') .eqs. ""
$       then
$           if lv_cfg_keys .eqs. ""
$           then
$               lv_cfg_keys == lv_key
$           else
$               lv_cfg_keys == lv_cfg_keys + "," + lv_key
$           endif
$       endif
$       lv_cfg_'lv_sym' == lv_value
$       return
$!
$GET:
$       lv_out = lv_arg_2
$       lv_key = lv_arg_3
$       gosub key_to_symbol
$       lv_value = lv_arg_4
$       if f$type(lv_cfg_'lv_sym') .nes. ""
$       then
$           lv_value = lv_cfg_'lv_sym'
$       endif
$       'lv_out' == lv_value
$       return
$!
$LOAD:
$       file exists lv_cfg_cached 'lv_cache'
$       if lv_cfg_cached .nes. ""
$       then
$           @'lv_cache'
$           return
$       endif
$!
$!      Collect the file list first: the configuration files may use
$!      F$SEARCH themselves, which would disturb a search in progress.
$!
$       lv_files = ""
$find_loop:
$       lv_file = f$search("LARAVEL$APP:[CONFIG]*.COM", 1)
$       if lv_file .nes. ""
$       then
$           lv_files = lv_files + lv_file + ","
$           goto find_loop
$       endif
$       lv_i = 0
$load_loop:
$       lv_file = f$element(lv_i, ",", lv_files)
$       if lv_file .eqs. "" .or. lv_file .eqs. ","
$       then
$           return
$       endif
$       @'lv_file'
$       lv_i = lv_i + 1
$       goto load_loop
$!
$SHOW:
$       lv_prefix = f$edit(lv_arg_2, "LOWERCASE,COLLAPSE")
$       lv_i = 0
$show_loop:
$       lv_key = f$element(lv_i, ",", lv_cfg_keys)
$       lv_i = lv_i + 1
$       if lv_key .eqs. "," .or. lv_key .eqs. ""
$       then
$           return
$       endif
$       if f$extract(0, f$length(lv_prefix), lv_key) .nes. lv_prefix
$       then
$           goto show_loop
$       endif
$       gosub key_to_symbol
$       write sys$output f$fao("  !32AS !AS", lv_key, lv_cfg_'lv_sym')
$       goto show_loop
$!
$CACHE:
$       open/write/error=cache_failed lv_cfg_cache 'lv_cache'
$       write lv_cfg_cache "$! Configuration cache written by ARTISAN CONFIG:CACHE"
$       write lv_cfg_cache "$! on ", f$time(), ".  Do not edit; run CONFIG:CLEAR."
$       lv_i = 0
$cache_loop:
$       lv_key = f$element(lv_i, ",", lv_cfg_keys)
$       lv_i = lv_i + 1
$       if lv_key .eqs. "," .or. lv_key .eqs. ""
$       then
$           goto end_cache_loop
$       endif
$       gosub key_to_symbol
$       lv_value = lv_cfg_'lv_sym'
$       str dcl_quote lv_cfg_literal lv_value
$       write lv_cfg_cache "$       config set ", lv_key, " ", lv_cfg_literal
$       goto cache_loop
$end_cache_loop:
$       write lv_cfg_cache "$       exit 1"
$       close lv_cfg_cache
$       return
$cache_failed:
$       write sys$error "%LARAVEL-E-NOCACHE, cannot write ", lv_cache
$       status = %X10000002
$       return
$!
$CLEAR:
$       file delete 'lv_cache'
$       return
$!
$!+
$! Description:   Stores and retrieves configuration values.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
