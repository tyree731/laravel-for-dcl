$!
$! TEST.COM - ARTISAN TEST
$!
$! Usage:  ARTISAN TEST [/FILTER=text] [/STOP_ON_FAILURE] [/PATH=directory]
$!                      [/ANSI | /NOANSI]
$!
$! Runs every procedure named *TEST.COM (ExampleTest.com) under LARAVEL$APP:[TESTS...], or
$! under the directory given by /PATH (the framework's own suite uses this,
$! see [TESTS]RUN_TESTS.COM at the top of the distribution).  Each
$! "$test_...: subroutine" in a file is one test; the file is called with
$! the subroutine name as P1 (end each test file with "$ call 'p1'").
$!
$! The report looks like Laravel's (Collision's): a PASS or FAIL badge
$! per file, a check mark or a cross per test with its time on the
$! right, the failures after the last file, then the totals.  Unit tests
$! run before the rest, as in Laravel's phpunit.xml.  Colors are used on a
$! terminal; /ANSI and /NOANSI (--ansi, --no-ansi) force them on or off.
$!
$! Tests use a fresh database: config database.path points at
$! STORAGE/FRAMEWORK/TESTING and the migrations are run anew for each file,
$! like Laravel's RefreshDatabase.  TEST and ASSERT are available as helpers
$! (see TestCase.com).
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       test :== @laravel$illuminate:TestCase
$       assert :== @laravel$illuminate:TestCase assert
$       lv_tr_filter = ""
$       if f$type(lv_q_filter) .nes. ""
$       then
$           lv_tr_filter = f$edit(lv_q_filter, "LOWERCASE")
$       endif
$       lv_tr_stop_on_failure = f$type(lv_q_stop_on_failure) .nes. ""
$       lv_test_assertions == 0
$       lv_test_failures == 0
$       lv_tr_passed = 0
$       lv_tr_failed = 0
$       gosub clock
$       lv_tr_started = lv_tr_now
$       lv_tr_report = ""
$       gosub styles
$       config set database.path "LARAVEL$APP:[STORAGE.FRAMEWORK.TESTING]"
$       config set logging.default "null"
$!
$! Collect the test files first (tests use F$SEARCH too).
$!
$       lv_tr_spec = "LARAVEL$APP:[TESTS...]*TEST.COM"
$       if f$type(lv_q_path) .nes. ""
$       then
$           lv_tr_spec = f$parse(lv_q_path, , , "DEVICE") + -
                         (f$parse(lv_q_path, , , "DIRECTORY") - "]") + -
                         "...]*TEST.COM"
$       endif
$       lv_tr_files = ""
$       lv_tr_unit_files = ""
$find_loop:
$       lv_tr_file = f$search(lv_tr_spec, 9)
$       if lv_tr_file .eqs. ""
$       then
$           goto end_find_loop
$       endif
$       lv_tr_directory = f$edit(f$parse(lv_tr_file, , , "DIRECTORY"), "UPCASE")
$       lv_tr_length = f$length(lv_tr_directory)
$       if f$locate(".UNIT]", lv_tr_directory) .lt. lv_tr_length .or. -
           f$locate(".UNIT.", lv_tr_directory) .lt. lv_tr_length
$       then
$           lv_tr_unit_files = lv_tr_unit_files + lv_tr_file + ","
$       else
$           lv_tr_files = lv_tr_files + lv_tr_file + ","
$       endif
$       goto find_loop
$end_find_loop:
$       lv_tr_files = lv_tr_unit_files + lv_tr_files
$       lv_tr_f = 0
$file_loop:
$       lv_tr_file = f$element(lv_tr_f, ",", lv_tr_files)
$       lv_tr_f = lv_tr_f + 1
$       if lv_tr_file .eqs. "," .or. lv_tr_file .eqs. ""
$       then
$           goto end_file_loop
$       endif
$!
$!      The title is the path from the TESTS directory down, written as
$!      Laravel writes the class: Tests\Feature\ExampleTest.  The
$!      extended parse style gives names the case they have on an ODS-5
$!      disk; each part gets a capital either way.
$!
$       lv_tr_style = f$getjpi("", "PARSE_STYLE_PERM")
$       set noon
$       set process/parse_style=extended
$       set on
$       lv_tr_path = (f$parse(lv_tr_file, , , "DIRECTORY") - "[" - "]") + -
                     "." + f$parse(lv_tr_file, , , "NAME")
$       if lv_tr_style .nes. "" .and. lv_tr_style .nes. "EXTENDED"
$       then
$           set process/parse_style='lv_tr_style'
$       endif
$       lv_tr_at = f$locate("TESTS.", f$edit(lv_tr_path, "UPCASE"))
$       if lv_tr_at .lt. f$length(lv_tr_path)
$       then
$           lv_tr_path = f$extract(lv_tr_at, 999, lv_tr_path)
$       endif
$       lv_tr_title = ""
$       lv_tr_k = 0
$title_loop:
$       lv_tr_part = f$element(lv_tr_k, ".", lv_tr_path)
$       lv_tr_k = lv_tr_k + 1
$       if lv_tr_part .eqs. "."
$       then
$           goto end_title_loop
$       endif
$       if f$edit(lv_tr_part, "UPCASE") .eqs. lv_tr_part
$       then
$!
$!          An all-capitals name (ODS-2, or a lower-case host name): use
$!          a capital and lower case.
$!
$           lv_tr_part = f$edit(lv_tr_part, "LOWERCASE")
$           lv_tr_length = f$length(lv_tr_part)
$           if lv_tr_length .gt. 4 .and. -
               f$extract(lv_tr_length - 4, 4, lv_tr_part) .eqs. "test"
$           then
$               lv_tr_part = f$extract(0, lv_tr_length - 4, lv_tr_part) + "Test"
$           endif
$       endif
$       lv_tr_part = f$edit(f$extract(0, 1, lv_tr_part), "UPCASE") + -
                     f$extract(1, 999, lv_tr_part)
$       if lv_tr_title .nes. ""
$       then
$           lv_tr_title = lv_tr_title + "\"
$       endif
$       lv_tr_title = lv_tr_title + lv_tr_part
$       goto title_loop
$end_title_loop:
$!
$!      The test subroutines: lines "$test_name: subroutine".
$!
$       lv_tr_tests = ""
$       open/read in 'lv_tr_file'
$scan_loop:
$       read/end_of_file=end_scan_loop in lv_tr_line
$       lv_tr_line = f$edit(lv_tr_line, "COMPRESS,LOWERCASE")
$       if f$extract(0, 6, lv_tr_line) .nes. "$test_" .or. -
           f$locate(": subroutine", lv_tr_line) .ge. f$length(lv_tr_line)
$       then
$           goto scan_loop
$       endif
$       lv_tr_name = f$extract(1, f$locate(":", lv_tr_line) - 1, lv_tr_line)
$       if lv_tr_filter .eqs. "" .or. f$locate(lv_tr_filter, lv_tr_name) .lt. f$length(lv_tr_name) -
           .or. f$locate(lv_tr_filter, f$edit(lv_tr_title, "LOWERCASE")) .lt. -
           f$length(lv_tr_title)
$       then
$           lv_tr_tests = lv_tr_tests + lv_tr_name + ","
$       endif
$       goto scan_loop
$end_scan_loop:
$       close in
$       if lv_tr_tests .eqs. ""
$       then
$           goto file_loop
$       endif
$!
$!      A fresh database for each file.
$!
$       @laravel$illuminate:migrator fresh /quiet
$       lv_tr_results = ""
$       lv_tr_file_failed = 0
$       lv_tr_t = 0
$test_loop:
$       lv_tr_name = f$element(lv_tr_t, ",", lv_tr_tests)
$       lv_tr_t = lv_tr_t + 1
$       if lv_tr_name .eqs. "," .or. lv_tr_name .eqs. ""
$       then
$           goto end_test_loop
$       endif
$       lv_tr_failures_before = lv_test_failures
$       lv_test_message == ""
$       gosub clock
$       lv_tr_test_started = lv_tr_now
$       set noon
$       @'lv_tr_file' 'lv_tr_name'
$       lv_tr_outcome = $status
$       set on
$       gosub clock
$       lv_tr_hundredths = lv_tr_now - lv_tr_test_started
$       gosub seconds
$       if lv_tr_outcome .and. lv_test_failures .eq. lv_tr_failures_before
$       then
$           lv_tr_passed = lv_tr_passed + 1
$           lv_tr_results = lv_tr_results + "PASS" + lv_us + lv_tr_name + -
                            lv_us + lv_tr_seconds + lv_rs
$       else
$           lv_tr_failed = lv_tr_failed + 1
$           lv_tr_file_failed = 1
$           if lv_test_failures .eq. lv_tr_failures_before
$           then
$               lv_test_failures == lv_test_failures + 1
$               lv_test_message == f$message(lv_tr_outcome)
$           endif
$           lv_tr_results = lv_tr_results + "FAIL" + lv_us + lv_tr_name + -
                            lv_us + lv_tr_seconds + lv_rs
$           lv_tr_label_of = lv_tr_name
$           gosub label
$           lv_tr_report = lv_tr_report + lv_tr_title + lv_us + -
                           lv_tr_label + lv_us + lv_test_message + lv_rs
$       endif
$       goto test_loop
$end_test_loop:
$       lv_tr_badge = lv_tr_pass_badge + " PASS " + lv_tr_off
$       if lv_tr_file_failed
$       then
$           lv_tr_badge = lv_tr_fail_badge + " FAIL " + lv_tr_off
$       endif
$       write sys$output ""
$       write sys$output "  ", lv_tr_badge, " ", lv_tr_title
$       lv_tr_r = 0
$result_loop:
$       lv_tr_result = f$element(lv_tr_r, lv_rs, lv_tr_results)
$       lv_tr_r = lv_tr_r + 1
$       if lv_tr_result .eqs. lv_rs .or. lv_tr_result .eqs. ""
$       then
$           goto end_result_loop
$       endif
$       lv_tr_icon = lv_tr_green + lv_tr_check + lv_tr_off
$       if f$element(0, lv_us, lv_tr_result) .eqs. "FAIL"
$       then
$           lv_tr_icon = lv_tr_red + lv_tr_cross + lv_tr_off
$       endif
$       lv_tr_label_of = f$element(1, lv_us, lv_tr_result)
$       gosub label
$       lv_tr_seconds = f$element(2, lv_us, lv_tr_result)
$!
$!      "  X label ...spaces... 0.12s  ", as wide as the terminal.
$!
$       lv_tr_pad = lv_tr_width - 4 - f$length(lv_tr_label) - -
                    f$length(lv_tr_seconds) - 2
$       if lv_tr_pad .lt. 1
$       then
$           lv_tr_pad = 1
$       endif
$       write sys$output "  ", lv_tr_icon, " ", lv_tr_gray, lv_tr_label, -
            f$fao("!#* ", lv_tr_pad), lv_tr_seconds, lv_tr_off
$       goto result_loop
$end_result_loop:
$       if lv_tr_file_failed .and. lv_tr_stop_on_failure
$       then
$           goto end_file_loop
$       endif
$       goto file_loop
$end_file_loop:
$       if lv_tr_passed + lv_tr_failed .eq. 0
$       then
$           write sys$output ""
$           write sys$output "  ", lv_tr_info_badge, " INFO ", lv_tr_off, -
                " No tests found."
$           write sys$output ""
$           goto exit
$       endif
$!
$!      The failures, each under a rule, as Laravel lists them.
$!
$       lv_tr_rule = "-"
$       if lv_tr_unicode
$       then
$           lv_tr_rule = "─"
$       endif
$rule_loop:
$       if f$length(lv_tr_rule) .lt. lv_tr_width - 4
$       then
$           lv_tr_rule = lv_tr_rule + lv_tr_rule
$           goto rule_loop
$       endif
$       lv_tr_rule = f$extract(0, lv_tr_width - 4, lv_tr_rule)
$       lv_tr_r = 0
$report_loop:
$       lv_tr_entry = f$element(lv_tr_r, lv_rs, lv_tr_report)
$       lv_tr_r = lv_tr_r + 1
$       if lv_tr_entry .eqs. lv_rs .or. lv_tr_entry .eqs. ""
$       then
$           goto end_report_loop
$       endif
$       write sys$output "  ", lv_tr_red, lv_tr_rule, lv_tr_off
$       write sys$output "  ", lv_tr_fail_badge, " FAILED ", lv_tr_off, " ", -
            lv_tr_bold, f$element(0, lv_us, lv_tr_entry), lv_tr_off, -
            lv_tr_gray, " > ", lv_tr_off, f$element(1, lv_us, lv_tr_entry)
$       write sys$output "  ", f$element(2, lv_us, lv_tr_entry)
$       write sys$output ""
$       goto report_loop
$end_report_loop:
$!
$!      "Tests:    1 failed, 27 passed (66 assertions)" and the duration.
$!
$       lv_tr_summary = lv_tr_green + f$fao("!UL passed", lv_tr_passed) + -
                        lv_tr_off
$       if lv_tr_failed .gt. 0
$       then
$           lv_tr_summary = lv_tr_red + f$fao("!UL failed", lv_tr_failed) + -
                            lv_tr_off + lv_tr_gray + "," + lv_tr_off + " " + -
                            lv_tr_summary
$       endif
$       gosub clock
$       lv_tr_hundredths = lv_tr_now - lv_tr_started
$       gosub seconds
$       if lv_tr_seconds .eqs. ""
$       then
$           lv_tr_seconds = "0.00s"
$       endif
$       if lv_tr_report .eqs. ""
$       then
$           write sys$output ""
$       endif
$       write sys$output "  ", lv_tr_gray, "Tests:", lv_tr_off, "    ", -
            lv_tr_summary, lv_tr_gray, -
            f$fao(" (!UL assertion!%S)", lv_test_assertions), lv_tr_off
$       write sys$output "  ", lv_tr_gray, "Duration:", lv_tr_off, " ", -
            lv_tr_seconds
$       write sys$output ""
$       if lv_tr_failed .gt. 0
$       then
$           status = lv_s_failure
$       endif
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutines.
$! -------------------------------------------------------------------------
$!
$! The styles: ANSI colors on a terminal (or with /ANSI), none otherwise
$! (or with /NOANSI); the check mark and cross; the width of a line.
$!
$styles:
$       lv_tr_ansi = f$getdvi("SYS$OUTPUT", "TRM")
$       if f$type(lv_q_ansi) .nes. ""
$       then
$           lv_tr_ansi = lv_q_ansi
$       endif
$       lv_tr_width = 80
$       if f$getdvi("SYS$OUTPUT", "TRM")
$       then
$           lv_tr_width = f$getdvi("SYS$OUTPUT", "DEVBUFSIZ")
$       endif
$       if lv_tr_width .lt. 60
$       then
$           lv_tr_width = 60
$       endif
$!
$!      A real VT terminal has no check mark: use the characters only when
$!      the interpreter speaks UTF-8 (it then measures one as length 1).
$!
$       lv_tr_check = "✓"
$       lv_tr_cross = "⨯"
$       lv_tr_unicode = f$length(lv_tr_check) .eq. 1
$       if .not. lv_tr_unicode
$       then
$           lv_tr_check = "+"
$           lv_tr_cross = "x"
$       endif
$       lv_tr_off = ""
$       lv_tr_bold = ""
$       lv_tr_gray = ""
$       lv_tr_green = ""
$       lv_tr_red = ""
$       lv_tr_pass_badge = ""
$       lv_tr_fail_badge = ""
$       lv_tr_info_badge = ""
$       if lv_tr_ansi
$       then
$           lv_tr_esc[0,8] = 27
$           lv_tr_off = lv_tr_esc + "[0m"
$           lv_tr_bold = lv_tr_esc + "[1m"
$           lv_tr_gray = lv_tr_esc + "[90m"
$           lv_tr_green = lv_tr_esc + "[1;32m"
$           lv_tr_red = lv_tr_esc + "[1;31m"
$           lv_tr_pass_badge = lv_tr_esc + "[1;30;42m"
$           lv_tr_fail_badge = lv_tr_esc + "[1;37;41m"
$           lv_tr_info_badge = lv_tr_esc + "[1;37;44m"
$       endif
$       return
$!
$! The time of day in hundredths of a second, in lv_tr_now.
$!
$clock:
$       lv_tr_clock = f$cvtime(, , "TIME")
$       lv_tr_now = ((f$integer(f$element(0, ":", lv_tr_clock)) * 60 + -
                    f$integer(f$element(1, ":", lv_tr_clock))) * 60 + -
                    f$integer(f$extract(6, 2, lv_tr_clock))) * 100 + -
                    f$integer(f$extract(9, 2, lv_tr_clock))
$       return
$!
$! lv_tr_hundredths as "1.23s" in lv_tr_seconds; "" for 0.00, which
$! Laravel does not show.  A run that passes midnight adds a day.
$!
$seconds:
$       if lv_tr_hundredths .lt. 0
$       then
$           lv_tr_hundredths = lv_tr_hundredths + 8640000
$       endif
$       lv_tr_seconds = ""
$       if lv_tr_hundredths .gt. 0
$       then
$           lv_tr_seconds = f$fao("!UL.!2ZLs", lv_tr_hundredths / 100, -
                lv_tr_hundredths - (lv_tr_hundredths / 100) * 100)
$       endif
$       return
$!
$! The label of test lv_tr_label_of: test_a_user_can_be_created becomes
$! "a user can be created".
$!
$label:
$       lv_tr_label = lv_tr_label_of - "test_"
$space_loop:
$       lv_tr_underscore = f$locate("_", lv_tr_label)
$       if lv_tr_underscore .lt. f$length(lv_tr_label)
$       then
$           lv_tr_label[lv_tr_underscore, 1] := " "
$           goto space_loop
$       endif
$       return
$!
$!+
$! Description:   Run the application tests
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!     3-DEC-2026  0.0.1  Report in Laravel's format: icons, times, colors,
$!                        failures after the run, unit tests first.
$!-
