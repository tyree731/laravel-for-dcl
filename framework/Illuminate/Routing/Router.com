$!
$! Router.com - Register, match and dispatch routes (Laravel's Route).
$!
$! Registering routes (ROUTES/WEB.COM):
$!
$!      ROUTE GET|POST|PUT|PATCH|DELETE|OPTIONS|ANY uri action
$!            [/NAME=name] [/MIDDLEWARE=(m,...)]
$!      ROUTE MATCH "GET,POST" uri action [...]
$!      ROUTE VIEW uri view-name
$!      ROUTE REDIRECT uri destination [/STATUS=n]
$!      ROUTE NAME name                 name the last route  (->name())
$!      ROUTE MIDDLEWARE m              add to the last route (->middleware())
$!      ROUTE GROUP [/PREFIX=p] [/MIDDLEWARE=m] [/NAME=prefix.]
$!                                      (a prefix is lower-cased, as DCL
$!                                      upper-cases unquoted qualifiers)
$!      ROUTE END                       end the innermost group
$!
$!      $       route get "/" "WelcomeController@index" /name=home
$!      $       route get "/users/{id}" "UserController@show"
$!      $       route name users.show
$!      $       route get "/hello/{name?}" "view hello"
$!
$! An action is either "Controller@method" (APP/HTTP/CONTROLLERS/
$! CONTROLLER.COM is run with the method as P1; "Controller" alone runs
$! method INVOKE) or any DCL command line, Laravel's closure route.  Route
$! parameters ({id}, optional {id?}) become local symbols visible to the
$! action, so a controller or view simply uses "id".
$!
$! Other actions:
$!      ROUTE URL out name [param ...]  URL of a named route  (route())
$!      ROUTE HAS out name              "TRUE" if the named route exists
$!      ROUTE LOAD                      run the route files (or the cache)
$!      ROUTE DISPATCH                  match the request and run it (kernel)
$!      ROUTE LIST [/METHOD=m] [/PATH=p] [/NAME=n]  print the routes
$!      ROUTE CACHE / ROUTE CLEAR       write / delete the route cache
$!
$! Routes are global symbols: LV_ROUTE_COUNT and, for route n,
$! LV_ROUTE_n_METHOD, _URI, _ACTION, _NAME and _MIDDLEWARE.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       lv_rt_cache = "LARAVEL$APP:[BOOTSTRAP.CACHE]ROUTES.COM"
$       lv_argv = p1 + lv_us + p2 + lv_us + p3 + lv_us + p4 + lv_us + -
                  p5 + lv_us + p6 + lv_us + p7 + lv_us + p8
$!
$!      How many leading parameters are positional depends on the action:
$!      a URI such as "/users" must not be taken for a qualifier.
$!
$       lv_rt_first = f$edit(p1, "UPCASE,TRIM")
$       lv_argn = 2
$       lv_argq = ""
$       lv_rt_three = "/GET/POST/PUT/PATCH/DELETE/OPTIONS/ANY/VIEW/REDIRECT/"
$       if f$locate("/" + lv_rt_first + "/", lv_rt_three) .lt. -
           f$length(lv_rt_three)
$       then
$           lv_argn = 3
$       endif
$       if lv_rt_first .eqs. "MATCH"
$       then
$           lv_argn = 4
$       endif
$       if lv_rt_first .eqs. "GROUP" .or. lv_rt_first .eqs. "LIST"
$       then
$           lv_argn = 1
$       endif
$       if lv_rt_first .eqs. "URL"
$       then
$           lv_argn = 8
$       endif
$       @laravel$illuminate:args
$       lv_rt_verbs = "/GET/POST/PUT/PATCH/DELETE/OPTIONS/ANY/"
$       lv_rt_actions = "/MATCH/VIEW/REDIRECT/NAME/MIDDLEWARE/GROUP/END/URL/" + -
                        "HAS/LOAD/DISPATCH/RUN/LIST/CACHE/CLEAR/"
$       lv_rt_action = f$edit(lv_arg_1, "UPCASE")
$       if lv_rt_action .nes. "" .and. -
           f$locate("/" + lv_rt_action + "/", lv_rt_verbs) .lt. -
           f$length(lv_rt_verbs)
$       then
$           lv_rt_method = lv_rt_action
$           lv_rt_uri = lv_arg_2
$           lv_rt_target = lv_arg_3
$           gosub add_route
$           goto exit
$       endif
$       if lv_rt_action .eqs. "" .or. -
           f$locate("/" + lv_rt_action + "/", lv_rt_actions) .ge. -
           f$length(lv_rt_actions)
$       then
$           write sys$error "%LARAVEL-E-BADACTION, unknown ROUTE action: ", p1
$           status = %X10000002
$           goto exit
$       endif
$       gosub 'lv_rt_action'
$exit:
$       @laravel$illuminate:args restore
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Registration.
$! -------------------------------------------------------------------------
$!
$! Add a route from lv_rt_method, lv_rt_uri and lv_rt_target, applying the
$! open groups and the /NAME and /MIDDLEWARE qualifiers.
$!
$add_route:
$       if f$type(lv_route_group_depth) .eqs. ""
$       then
$           lv_route_group_depth == 0
$       endif
$       lv_rt_prefix = ""
$       lv_rt_name_prefix = ""
$       lv_rt_mw = ""
$       lv_rt_d = 0
$group_loop:
$       lv_rt_d = lv_rt_d + 1
$       if lv_rt_d .gt. lv_route_group_depth
$       then
$           goto end_group_loop
$       endif
$       lv_rt_prefix = lv_rt_prefix + lv_route_group_'lv_rt_d'_prefix
$       lv_rt_name_prefix = lv_rt_name_prefix + lv_route_group_'lv_rt_d'_name
$       lv_rt_mw = lv_rt_mw + lv_route_group_'lv_rt_d'_middleware + ","
$       goto group_loop
$end_group_loop:
$       lv_rt_path = lv_rt_prefix + "/" + lv_rt_uri
$       gosub normalize_path
$       lv_route_count == lv_route_count + 1
$       lv_rt_n = lv_route_count
$       lv_route_'lv_rt_n'_method == f$edit(lv_rt_method, "UPCASE,COLLAPSE")
$       lv_route_'lv_rt_n'_uri == lv_rt_path
$       lv_route_'lv_rt_n'_action == lv_rt_target
$       lv_route_'lv_rt_n'_name == ""
$       lv_route_'lv_rt_n'_middleware == lv_rt_mw
$       if f$type(lv_q_name) .nes. ""
$       then
$           lv_route_'lv_rt_n'_name == f$edit(lv_rt_name_prefix + lv_q_name, -
                                              "LOWERCASE")
$       endif
$       if f$type(lv_q_middleware) .nes. ""
$       then
$           lv_route_'lv_rt_n'_middleware == lv_rt_mw + lv_q_middleware
$       endif
$       lv_route_last_name_prefix == lv_rt_name_prefix
$       return
$!
$! Collapse "//" and remove a trailing "/" from lv_rt_path.
$!
$normalize_path:
$       lv_rt_at = f$locate("//", lv_rt_path)
$       if lv_rt_at .lt. f$length(lv_rt_path)
$       then
$           lv_rt_path = f$extract(0, lv_rt_at, lv_rt_path) + -
                         f$extract(lv_rt_at + 1, f$length(lv_rt_path), lv_rt_path)
$           goto normalize_path
$       endif
$       if f$length(lv_rt_path) .gt. 1 .and. -
           f$extract(f$length(lv_rt_path), 1, " " + lv_rt_path) .eqs. "/"
$       then
$           lv_rt_path = f$extract(0, f$length(lv_rt_path) - 1, lv_rt_path)
$       endif
$       return
$!
$MATCH:
$       lv_rt_method = lv_arg_2
$       lv_rt_uri = lv_arg_3
$       lv_rt_target = lv_arg_4
$       gosub add_route
$       return
$!
$VIEW:
$       lv_rt_method = "GET"
$       lv_rt_uri = lv_arg_2
$       lv_rt_target = "view " + lv_arg_3
$       gosub add_route
$       return
$!
$REDIRECT:
$       lv_rt_method = "ANY"
$       lv_rt_uri = lv_arg_2
$       lv_rt_code = "302"
$       if f$type(lv_q_status) .nes. ""
$       then
$           lv_rt_code = lv_q_status
$       endif
$       lv_rt_target = "redirect """ + lv_arg_3 + """ /status=" + lv_rt_code
$       gosub add_route
$       return
$!
$NAME:
$       lv_rt_n = lv_route_count
$       lv_route_'lv_rt_n'_name == f$edit(lv_route_last_name_prefix + -
                                          lv_arg_2, "LOWERCASE")
$       return
$!
$MIDDLEWARE:
$       lv_rt_n = lv_route_count
$       lv_route_'lv_rt_n'_middleware == lv_route_'lv_rt_n'_middleware + -
                                         "," + lv_arg_2
$       return
$!
$GROUP:
$       if f$type(lv_route_group_depth) .eqs. ""
$       then
$           lv_route_group_depth == 0
$       endif
$       lv_route_group_depth == lv_route_group_depth + 1
$       lv_rt_d = lv_route_group_depth
$       lv_route_group_'lv_rt_d'_prefix == ""
$       lv_route_group_'lv_rt_d'_name == ""
$       lv_route_group_'lv_rt_d'_middleware == ""
$       if f$type(lv_q_prefix) .nes. ""
$       then
$           lv_route_group_'lv_rt_d'_prefix == "/" + -
                (f$edit(lv_q_prefix, "LOWERCASE") - "/")
$       endif
$       if f$type(lv_q_name) .nes. ""
$       then
$           lv_route_group_'lv_rt_d'_name == lv_q_name
$       endif
$       if f$type(lv_q_middleware) .nes. ""
$       then
$           lv_route_group_'lv_rt_d'_middleware == lv_q_middleware
$       endif
$       return
$!
$END:
$       if lv_route_group_depth .gt. 0
$       then
$           lv_route_group_depth == lv_route_group_depth - 1
$       endif
$       return
$!
$! -------------------------------------------------------------------------
$! Named routes.
$! -------------------------------------------------------------------------
$!
$! Find the route named lv_rt_name; lv_rt_found is its number or 0.
$!
$find_named:
$       lv_rt_found = 0
$       lv_rt_name = f$edit(lv_rt_name, "LOWERCASE,COLLAPSE")
$       lv_rt_n = 0
$find_named_loop:
$       lv_rt_n = lv_rt_n + 1
$       if lv_rt_n .gt. lv_route_count
$       then
$           return
$       endif
$       if lv_route_'lv_rt_n'_name .nes. lv_rt_name
$       then
$           goto find_named_loop
$       endif
$       lv_rt_found = lv_rt_n
$       return
$!
$URL:
$       lv_rt_out = lv_arg_2
$       lv_rt_name = lv_arg_3
$       gosub find_named
$       if lv_rt_found .eq. 0
$       then
$           write sys$error "%LARAVEL-E-NOROUTE, route not defined: ", lv_rt_name
$           'lv_rt_out' == ""
$           status = %X10000002
$           return
$       endif
$!
$!      Fill each {placeholder} with the next parameter, in order.
$!
$       lv_rt_pattern = lv_route_'lv_rt_found'_uri
$       lv_rt_url = ""
$       lv_rt_param = 3
$url_loop:
$       lv_rt_open = f$locate("{", lv_rt_pattern)
$       if lv_rt_open .ge. f$length(lv_rt_pattern)
$       then
$           goto end_url_loop
$       endif
$       lv_rt_close = f$locate("}", lv_rt_pattern)
$       lv_rt_param = lv_rt_param + 1
$       lv_rt_value = ""
$       if lv_rt_param .le. lv_argc
$       then
$           lv_rt_value = lv_arg_'lv_rt_param'
$       endif
$       lv_rt_url = lv_rt_url + f$extract(0, lv_rt_open, lv_rt_pattern) + -
                    lv_rt_value
$       lv_rt_pattern = f$extract(lv_rt_close + 1, f$length(lv_rt_pattern), -
                                  lv_rt_pattern)
$       goto url_loop
$end_url_loop:
$       lv_rt_path = lv_rt_url + lv_rt_pattern
$       gosub normalize_path
$       'lv_rt_out' == lv_rt_path
$       return
$!
$HAS:
$       lv_rt_out = lv_arg_2
$       lv_rt_name = lv_arg_3
$       gosub find_named
$       'lv_rt_out' == "FALSE"
$       if lv_rt_found .gt. 0
$       then
$           'lv_rt_out' == "TRUE"
$       endif
$       return
$!
$! -------------------------------------------------------------------------
$! Loading and caching.
$! -------------------------------------------------------------------------
$LOAD:
$       lv_route_count == 0
$       lv_route_group_depth == 0
$       file exists lv_rt_found 'lv_rt_cache'
$       if lv_rt_found .nes. ""
$       then
$           @'lv_rt_cache'
$           return
$       endif
$       lv_rt_i = 0
$load_loop:
$       lv_rt_entry = f$element(lv_rt_i, ",", lv_app_routes)
$       lv_rt_i = lv_rt_i + 1
$       if lv_rt_entry .eqs. "," .or. lv_rt_entry .eqs. ""
$       then
$           return
$       endif
$       lv_rt_kind = f$element(0, "=", lv_rt_entry)
$       lv_rt_file = "LARAVEL$APP:[ROUTES]" + f$element(1, "=", lv_rt_entry) + -
                     ".COM"
$       file exists lv_rt_found 'lv_rt_file'
$       if lv_rt_found .eqs. ""
$       then
$           goto load_loop
$       endif
$!
$!      API routes live under /api and use the "api" middleware group,
$!      as in Laravel.
$!
$       if lv_rt_kind .eqs. "API"
$       then
$           route group /prefix=api /middleware=api
$       endif
$       @'lv_rt_file'
$       if lv_rt_kind .eqs. "API"
$       then
$           route end
$       endif
$       goto load_loop
$!
$CACHE:
$       open/write/error=cache_failed lv_rt_out 'lv_rt_cache'
$       write lv_rt_out "$! Route cache written by ARTISAN ROUTE:CACHE on ", -
            f$time()
$       write lv_rt_out "$! Do not edit; run ARTISAN ROUTE:CLEAR."
$       write lv_rt_out "$       lv_route_count == ", lv_route_count
$       lv_rt_n = 0
$cache_loop:
$       lv_rt_n = lv_rt_n + 1
$       if lv_rt_n .gt. lv_route_count
$       then
$           goto end_cache_loop
$       endif
$       lv_rt_fields = "METHOD,URI,ACTION,NAME,MIDDLEWARE"
$       lv_rt_f = 0
$cache_field_loop:
$       lv_rt_field = f$element(lv_rt_f, ",", lv_rt_fields)
$       lv_rt_f = lv_rt_f + 1
$       if lv_rt_field .eqs. ","
$       then
$           goto cache_loop
$       endif
$       lv_rt_value = lv_route_'lv_rt_n'_'lv_rt_field'
$       str dcl_quote lv_rt_literal lv_rt_value
$       write lv_rt_out "$       lv_route_", lv_rt_n, "_", lv_rt_field, -
            " == ", lv_rt_literal
$       goto cache_field_loop
$end_cache_loop:
$       write lv_rt_out "$       exit 1"
$       close lv_rt_out
$       return
$cache_failed:
$       write sys$error "%LARAVEL-E-NOCACHE, cannot write ", lv_rt_cache
$       status = %X10000002
$       return
$!
$CLEAR:
$       file delete 'lv_rt_cache'
$       return
$!
$! -------------------------------------------------------------------------
$! LIST: the route table, styled like "artisan route:list".
$! -------------------------------------------------------------------------
$LIST:
$!
$!      Two passes: the first finds the widest row, so that every row's
$!      dot leader ends in the same column (at least 72), the second
$!      prints.  The filters ignore case, as DCL folds unquoted values.
$!
$       lv_rt_width = 72
$       lv_rt_printing = 0
$       gosub list_pass
$       lv_rt_printing = 1
$       write sys$output ""
$       gosub list_pass
$       write sys$output ""
$       lv_rt_label = f$fao("Showing [!UL] route!%S", lv_rt_shown)
$       write sys$output f$fao("!#* !AS", -
            lv_rt_width - f$length(lv_rt_label), lv_rt_label)
$       write sys$output ""
$       return
$!
$list_pass:
$       lv_rt_shown = 0
$       lv_rt_n = 0
$list_loop:
$       lv_rt_n = lv_rt_n + 1
$       if lv_rt_n .gt. lv_route_count
$       then
$           return
$       endif
$       lv_rt_method = lv_route_'lv_rt_n'_method
$       lv_rt_uri = lv_route_'lv_rt_n'_uri
$       lv_rt_name = lv_route_'lv_rt_n'_name
$       lv_rt_target = lv_route_'lv_rt_n'_action
$       lv_rt_q = "METHOD"
$       lv_rt_value = lv_rt_method
$       gosub list_filter
$       if lv_rt_skip
$       then
$           goto list_loop
$       endif
$       lv_rt_q = "PATH"
$       lv_rt_value = lv_rt_uri
$       gosub list_filter
$       if lv_rt_skip
$       then
$           goto list_loop
$       endif
$       lv_rt_q = "NAME"
$       lv_rt_value = lv_rt_name
$       gosub list_filter
$       if lv_rt_skip
$       then
$           goto list_loop
$       endif
$       if lv_rt_method .eqs. "GET"
$       then
$           lv_rt_method = "GET|HEAD"
$       endif
$       lv_rt_method = lv_rt_method - "," - "," - ","
$       lv_rt_right = lv_rt_target
$       if lv_rt_name .nes. ""
$       then
$           lv_rt_right = lv_rt_name + " > " + lv_rt_target
$       endif
$!
$!      "  METHOD.... uri ..dots.. right": 15 columns besides the three.
$!
$       lv_rt_length = 15 + f$length(lv_rt_uri) + 2 + f$length(lv_rt_right)
$       if .not. lv_rt_printing
$       then
$           if lv_rt_length .gt. lv_rt_width
$           then
$               lv_rt_width = lv_rt_length
$           endif
$           goto list_loop
$       endif
$       lv_rt_dots = lv_rt_width - lv_rt_length + 2
$       write sys$output f$fao("  !10AS !AS !#*. !AS", lv_rt_method, -
            lv_rt_uri, lv_rt_dots, lv_rt_right)
$       lv_rt_shown = lv_rt_shown + 1
$       goto list_loop
$!
$! Skip the route (lv_rt_skip) when qualifier /lv_rt_q was given and its
$! value is not part of lv_rt_value, ignoring case.
$!
$list_filter:
$       lv_rt_skip = 0
$       if f$type(lv_q_'lv_rt_q') .eqs. ""
$       then
$           return
$       endif
$       lv_rt_want = f$edit(lv_q_'lv_rt_q', "UPCASE")
$       lv_rt_have = f$edit(lv_rt_value, "UPCASE")
$       if f$locate(lv_rt_want, lv_rt_have) .ge. f$length(lv_rt_have)
$       then
$           lv_rt_skip = 1
$       endif
$       return
$!
$! -------------------------------------------------------------------------
$! DISPATCH: find the route for the current request and run it.
$! -------------------------------------------------------------------------
$DISPATCH:
$       lv_rt_request_method = lv_req_method
$       if lv_rt_request_method .eqs. "HEAD"
$       then
$           lv_rt_request_method = "GET"
$       endif
$       lv_rt_path_matched = 0
$       lv_rt_n = 0
$dispatch_loop:
$       lv_rt_n = lv_rt_n + 1
$       if lv_rt_n .gt. lv_route_count
$       then
$           goto end_dispatch_loop
$       endif
$       lv_rt_pattern = lv_route_'lv_rt_n'_uri
$       gosub match_path
$       if .not. lv_rt_matched
$       then
$           goto dispatch_loop
$       endif
$       lv_rt_path_matched = 1
$       lv_rt_methods = "," + lv_route_'lv_rt_n'_method + ","
$       if lv_rt_methods .nes. ",ANY," .and. -
           f$locate("," + lv_rt_request_method + ",", lv_rt_methods) .ge. -
           f$length(lv_rt_methods)
$       then
$           goto dispatch_loop
$       endif
$!
$!      Found: run it in a fresh procedure level, so that the route
$!      parameters become that level's local symbols.
$!
$       lv_route_current == lv_rt_n
$       lv_route_params == lv_rt_params
$       lv_route_values == lv_rt_values
$       @laravel$illuminate:router run
$       status = $status
$       return
$end_dispatch_loop:
$       if lv_rt_path_matched
$       then
$           abort 405
$       else
$           abort 404
$       endif
$       status = $status
$       return
$!
$! Does lv_req_path match lv_rt_pattern?  Sets lv_rt_matched and the
$! parameter names (lv_rt_params) and values (lv_rt_values), LV_US lists.
$!
$match_path:
$       lv_rt_matched = 0
$       lv_rt_params = ""
$       lv_rt_values = ""
$       if lv_rt_pattern .eqs. "/" .or. lv_req_path .eqs. "/"
$       then
$           lv_rt_matched = lv_rt_pattern .eqs. lv_req_path
$           return
$       endif
$       lv_rt_s = 1
$segment_loop:
$       lv_rt_want = f$element(lv_rt_s, "/", lv_rt_pattern)
$       lv_rt_have = f$element(lv_rt_s, "/", lv_req_path)
$       lv_rt_s = lv_rt_s + 1
$       if lv_rt_want .eqs. "/" .and. lv_rt_have .eqs. "/"
$       then
$           lv_rt_matched = 1
$           return
$       endif
$       if lv_rt_want .eqs. "/"
$       then
$           return
$       endif
$       if f$extract(0, 1, lv_rt_want) .eqs. "{"
$       then
$           lv_rt_optional = f$locate("?}", lv_rt_want) .lt. f$length(lv_rt_want)
$           if lv_rt_have .eqs. "/" .and. .not. lv_rt_optional
$           then
$               return
$           endif
$           if lv_rt_have .eqs. "/"
$           then
$               lv_rt_have = ""
$           endif
$           lv_rt_params = lv_rt_params + (lv_rt_want - "{" - "}" - "?") + lv_us
$           lv_rt_values = lv_rt_values + lv_rt_have + lv_us
$           goto segment_loop
$       endif
$       if lv_rt_want .nes. lv_rt_have
$       then
$           return
$       endif
$       goto segment_loop
$!
$! -------------------------------------------------------------------------
$! RUN: the matched route's middleware and action.  Called by DISPATCH as
$! its own procedure level.
$! -------------------------------------------------------------------------
$RUN:
$       lv_rt_n = lv_route_current
$       lv_rt_target = lv_route_'lv_rt_n'_action
$!
$!      Route parameters become local symbols at this level.
$!
$       lv_rt_i = 0
$param_loop:
$       lv_rt_param = f$element(lv_rt_i, lv_us, lv_route_params)
$       if lv_rt_param .eqs. lv_us .or. lv_rt_param .eqs. ""
$       then
$           goto end_param_loop
$       endif
$       'lv_rt_param' = f$element(lv_rt_i, lv_us, lv_route_values)
$       lv_rt_i = lv_rt_i + 1
$       goto param_loop
$end_param_loop:
$!
$!      Middleware: the global stack, then the route's own.  A middleware
$!      that produces a response (abort, redirect) ends the pipeline.
$!
$       lv_rt_stack = lv_mw_global + "," + lv_route_'lv_rt_n'_middleware
$       lv_rt_phase = "HANDLE"
$       gosub run_middleware
$       if lv_resp_ready
$       then
$           return
$       endif
$!
$!      The action: a controller method, or a DCL command line.
$!
$       lv_rt_controller = f$element(0, "@", lv_rt_target)
$       lv_rt_valid = lv_rt_controller .nes. "" .and. -
                      f$locate(" ", lv_rt_target) .ge. f$length(lv_rt_target)
$       if lv_rt_valid
$       then
$           lv_rt_method = f$element(1, "@", lv_rt_target)
$           if lv_rt_method .eqs. "@"
$           then
$               lv_rt_method = "INVOKE"
$           endif
$           lv_rt_file = "LARAVEL$APP:[APP.HTTP.CONTROLLERS]" + -
                         lv_rt_controller + ".COM"
$           file exists lv_rt_found 'lv_rt_file'
$           if lv_rt_found .eqs. ""
$           then
$               write sys$error "%LARAVEL-E-NOCONTROLLER, controller not found: ", -
                    lv_rt_controller
$               status = %X10000002
$               return
$           endif
$           @'lv_rt_file' 'lv_rt_method'
$       else
$           'lv_rt_target'
$       endif
$       status = $status
$       if .not. status
$       then
$           return
$       endif
$       lv_rt_phase = "AFTER"
$       gosub run_middleware
$       return
$!
$! Run each middleware in lv_rt_stack for lv_rt_phase.  "name:params"
$! passes params as P2; aliases come from WITH_MIDDLEWARE /ALIAS.
$!
$run_middleware:
$       lv_rt_m = 0
$middleware_loop:
$       lv_rt_entry = f$element(lv_rt_m, ",", lv_rt_stack)
$       lv_rt_m = lv_rt_m + 1
$       if lv_rt_entry .eqs. ","
$       then
$           return
$       endif
$       lv_rt_mw = f$edit(f$element(0, ":", lv_rt_entry), "UPCASE,COLLAPSE")
$       if lv_rt_mw .eqs. ""
$       then
$           goto middleware_loop
$       endif
$       lv_rt_mw_args = f$element(1, ":", lv_rt_entry)
$       if lv_rt_mw_args .eqs. ":"
$       then
$           lv_rt_mw_args = ""
$       endif
$       if f$type(lv_mw_alias_'lv_rt_mw') .nes. ""
$       then
$           lv_rt_mw = lv_mw_alias_'lv_rt_mw'
$       endif
$       lv_rt_file = "LARAVEL$MIDDLEWARE:" + lv_rt_mw + ".COM"
$       file exists lv_rt_found 'lv_rt_file'
$       if lv_rt_found .eqs. ""
$       then
$           goto middleware_loop
$       endif
$       @'lv_rt_file' 'lv_rt_phase' "''lv_rt_mw_args'"
$       if lv_resp_ready .and. lv_rt_phase .eqs. "HANDLE"
$       then
$           return
$       endif
$       goto middleware_loop
$!
$!+
$! Description:   Route registration, matching, dispatch and URL generation.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!     3-DEC-2026  0.0.1  ROUTE LIST: filters ignore case; leaders align.
$!-
