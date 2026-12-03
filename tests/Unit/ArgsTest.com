$!
$! TESTS/UNIT/ARGS_TEST.COM - Argument and qualifier parsing (ARGS.COM).
$!
$       call 'p1'
$       exit $status
$!
$! A stand-in for a helper: pack the parameters the way every helper does.
$!
$parse: subroutine
$       lv_argv = p1 + lv_us + p2 + lv_us + p3 + lv_us + p4 + lv_us + -
                  p5 + lv_us + p6 + lv_us + p7 + lv_us + p8
$       @laravel$illuminate:args
$       endsubroutine
$!
$test_qualifiers_are_separated_from_arguments: subroutine
$       lv_argn = 0
$       lv_argq = ""
$       call parse "users.show" "/NAME=users.show" "/MIDDLEWARE=(auth,web)"
$       assert equals "1" lv_argc
$       assert equals "users.show" lv_arg_1
$       assert equals "users.show" lv_q_name
$       assert equals "auth,web" lv_q_middleware
$       endsubroutine
$!
$test_a_uri_stays_an_argument: subroutine
$       lv_argn = 0
$       lv_argq = ""
$       call parse "/users/{id}" "/"
$       assert equals "2" lv_argc
$       assert equals "/users/{id}" lv_arg_1
$       endsubroutine
$!
$test_negation_and_double_dash_forms: subroutine
$       lv_argn = 0
$       lv_argq = ""
$       call parse "/NOLOG" "--dry-run" "--path=x"
$       assert equals "FALSE" lv_q_log
$       assert equals "TRUE" lv_q_dry_run
$       assert equals "x" lv_q_path
$       endsubroutine
$!
$test_leading_arguments_are_always_positional: subroutine
$       lv_argn = 2
$       lv_argq = ""
$       call parse "GET" "/home" "/NAME=home"
$       assert equals "/home" lv_arg_2
$       assert equals "home" lv_q_name
$       endsubroutine
$!
$test_only_listed_qualifiers_are_accepted: subroutine
$       lv_argn = 0
$       lv_argq = "STATUS"
$       call parse "/home" "/STATUS=301"
$       assert equals "/home" lv_arg_1
$       assert equals "301" lv_q_status
$       endsubroutine
$!
$test_a_nested_helper_does_not_clobber_its_caller: subroutine
$!
$!      Act as a helper: parse here, call another helper (CONFIG parses
$!      its own arguments), then look at ours again.  A helper's CALL
$!      would be a level of its own, so the parse is done inline.
$!
$       lv_argv = "outer" + lv_us + "/OUTER"
$       lv_argn = 0
$       lv_argq = ""
$       @laravel$illuminate:args
$       config get lv_t_name app.name "x"
$       lv_t_arg = lv_arg_1
$       lv_t_q = lv_q_outer
$       @laravel$illuminate:args restore
$       assert equals "outer" lv_t_arg
$       assert equals "TRUE" lv_t_q
$       endsubroutine
$!
$!+
$! Description:   Unit tests for ARGS.COM.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
