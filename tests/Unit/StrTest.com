$!
$! TESTS/UNIT/STR_TEST.COM - The STR string helper (Illuminate\Support\Str).
$!
$! Run with the rest of the framework suite: @[TESTS]RUN_TESTS
$!
$       call 'p1'
$       exit $status
$!
$test_slug_makes_a_url_friendly_slug: subroutine
$       lv_t_in = "Laravel for DCL: It's ""Fine"""
$       str slug lv_t_out lv_t_in
$       assert equals "laravel-for-dcl-its-fine" lv_t_out
$       endsubroutine
$!
$test_snake_and_studly_convert_between_cases: subroutine
$       lv_t_in = "UserController"
$       str snake lv_t_out lv_t_in
$       assert equals "user_controller" lv_t_out
$       lv_t_in = "send_welcome_emails"
$       str studly lv_t_out lv_t_in
$       assert equals "SendWelcomeEmails" lv_t_out
$       endsubroutine
$!
$test_case_conversion_includes_quoted_text: subroutine
$       lv_t_in = "Say ""HELLO"""
$       str lower lv_t_out lv_t_in
$       assert equals "say ""hello""" lv_t_out
$       endsubroutine
$!
$test_html_escapes_markup: subroutine
$       lv_t_in = "<b>Tom & ""Jerry""</b>"
$       str html lv_t_out lv_t_in
$       assert equals "&lt;b&gt;Tom &amp; &quot;Jerry&quot;&lt;/b&gt;" lv_t_out
$       endsubroutine
$!
$test_json_escapes_quotes_and_backslashes: subroutine
$       lv_t_in = "C:\path ""x"""
$       str json lv_t_out lv_t_in
$       assert equals "C:\\path \""x\""" lv_t_out
$       endsubroutine
$!
$test_url_decode_handles_plus_and_percent: subroutine
$       lv_t_in = "Grace+Hopper%40navy.mil"
$       str url_decode lv_t_out lv_t_in
$       assert equals "Grace Hopper@navy.mil" lv_t_out
$       endsubroutine
$!
$test_replace_replaces_every_occurrence: subroutine
$       lv_t_in = "a.b.c"
$       str replace lv_t_out lv_t_in "." "::"
$       assert equals "a::b::c" lv_t_out
$       endsubroutine
$!
$test_limit_truncates_with_an_ellipsis: subroutine
$       lv_t_in = "The quick brown fox"
$       str limit lv_t_out lv_t_in 9
$       assert equals "The quick..." lv_t_out
$       endsubroutine
$!
$test_contains_and_starts_with_answer_true_or_false: subroutine
$       lv_t_in = "OpenVMS"
$       str contains lv_t_out lv_t_in "VMS"
$       assert equals "TRUE" lv_t_out
$       str starts_with lv_t_out lv_t_in "Linux"
$       assert equals "FALSE" lv_t_out
$       endsubroutine
$!
$test_dcl_quote_survives_a_round_trip: subroutine
$       lv_t_in = "it's ""quoted"""
$       str dcl_quote lv_t_out lv_t_in
$       lv_t_back = 'lv_t_out'
$       assert equals "it's ""quoted""" lv_t_back
$       endsubroutine
$!
$test_random_gives_the_requested_length: subroutine
$       str random lv_t_out 40
$       lv_t_length = f$length(lv_t_out)
$       assert equals "40" lv_t_length
$       str random lv_t_other 40
$       lv_t_differ = lv_t_out .nes. lv_t_other
$       assert true lv_t_differ
$       endsubroutine
$!
$!+
$! Description:   Unit tests for STR.COM.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
