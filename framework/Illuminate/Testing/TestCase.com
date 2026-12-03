$!
$! TestCase.com - HTTP tests and assertions (Laravel's TestCase).
$!
$! Usage (the "test" and "assert" helpers, defined by ARTISAN TEST):
$!
$!      TEST GET|POST|PUT|PATCH|DELETE uri [body] [/HEADER=(n:v,...)]
$!      TEST JSON method uri [body]     (sends Accept: application/json)
$!      ASSERT STATUS n                 ASSERT OK (any 2xx)
$!      ASSERT SEE text                 ASSERT DONT_SEE text
$!      ASSERT REDIRECT uri             ASSERT HEADER name value
$!      ASSERT EQUALS expected symbol   ASSERT TRUE symbol
$!
$!      $test_the_home_page_works: subroutine
$!      $       test get "/"
$!      $       assert status 200
$!      $       assert see "Laravel"
$!      $       endsubroutine
$!
$! TEST runs the request through the real HTTP kernel without a network:
$! LV_REQ_SOURCE is "SIMULATED", so the request comes from LV_SIM_ symbols
$! and the response stays in LV_RESP_ symbols and the file LV_TEST_BODY.
$!
$! A failed assertion leaves the reason in LV_TEST_MESSAGE and exits with
$! LV_S_FAILURE, which unwinds the test like a thrown exception; ARTISAN
$! TEST reports it after the run, as Laravel does.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       lv_tc_kind = f$edit(p1, "UPCASE,TRIM")
$       if lv_tc_kind .eqs. "ASSERT"
$       then
$           gosub assert
$           goto exit
$       endif
$       gosub request
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! A simulated request.
$! -------------------------------------------------------------------------
$request:
$       lv_tc_accept = "text/html"
$       lv_tc_method = lv_tc_kind
$       lv_tc_uri = p2
$       lv_tc_body = p3
$       lv_tc_extra = p4
$       if lv_tc_kind .eqs. "JSON"
$       then
$           lv_tc_accept = "application/json"
$           lv_tc_method = f$edit(p2, "UPCASE")
$           lv_tc_uri = p3
$           lv_tc_body = p4
$           lv_tc_extra = p5
$       endif
$       lv_sim_method == lv_tc_method
$       lv_sim_uri == lv_tc_uri
$       lv_sim_body == lv_tc_body
$       lv_sim_headers == "Host: localhost" + lv_rs + "Accept: " + lv_tc_accept
$       if lv_tc_body .nes. ""
$       then
$           lv_sim_headers == lv_sim_headers + lv_rs + -
                "Content-Type: application/x-www-form-urlencoded" + lv_rs + -
                "Content-Length: " + f$string(f$length(lv_tc_body))
$       endif
$       if f$edit(f$extract(0, 8, lv_tc_extra), "UPCASE") .eqs. "/HEADER="
$       then
$           lv_tc_list = f$extract(8, f$length(lv_tc_extra), lv_tc_extra) - -
                         "(" - ")"
$           gosub add_headers
$       endif
$       lv_req_source == "SIMULATED"
$       lv_resp_ready == 0
$       lv_test_body == "LARAVEL$APP:[STORAGE.FRAMEWORK.CACHE]TEST_RESPONSE.TMP"
$       @laravel$illuminate:HttpKernel
$       lv_req_source == "NETWORK"
$       return
$!
$! Add the "Name: value" pairs in lv_tc_list to the simulated headers.
$!
$add_headers:
$       lv_tc_i = 0
$header_loop:
$       lv_tc_header = f$element(lv_tc_i, ",", lv_tc_list)
$       if lv_tc_header .eqs. ","
$       then
$           return
$       endif
$       lv_sim_headers == lv_sim_headers + lv_rs + lv_tc_header
$       lv_tc_i = lv_tc_i + 1
$       goto header_loop
$!
$! -------------------------------------------------------------------------
$! Assertions.
$! -------------------------------------------------------------------------
$assert:
$       lv_tc_what = f$edit(p2, "UPCASE,TRIM")
$       lv_tc_known = "/STATUS/OK/SEE/DONT_SEE/REDIRECT/HEADER/EQUALS/TRUE/"
$       if lv_tc_what .eqs. "" .or. -
           f$locate("/" + lv_tc_what + "/", lv_tc_known) .ge. -
           f$length(lv_tc_known)
$       then
$           lv_tc_reason = "unknown assertion " + p2
$           goto failed
$       endif
$       lv_test_assertions == lv_test_assertions + 1
$       gosub a_'lv_tc_what'
$       return
$failed:
$       lv_test_message == "Failed asserting that " + lv_tc_reason + "."
$       lv_test_failures == lv_test_failures + 1
$       status = lv_s_failure
$       return
$!
$a_status:
$       if lv_resp_status .ne. f$integer(p3)
$       then
$           lv_tc_reason = "response status " + f$string(lv_resp_status) + -
                           " is " + p3
$           goto failed
$       endif
$       return
$!
$a_ok:
$       if lv_resp_status .lt. 200 .or. lv_resp_status .gt. 299
$       then
$           lv_tc_reason = "response status " + f$string(lv_resp_status) + -
                           " is successful"
$           goto failed
$       endif
$       return
$!
$a_see:
$a_dont_see:
$       lv_tc_found = 0
$       open/read/error=end_see_loop lv_tc_in 'lv_test_body'
$see_loop:
$       read/end_of_file=end_see_loop lv_tc_in lv_tc_line
$       if f$locate(p3, lv_tc_line) .lt. f$length(lv_tc_line)
$       then
$           lv_tc_found = 1
$           goto end_see_loop
$       endif
$       goto see_loop
$end_see_loop:
$       if f$trnlnm("LV_TC_IN") .nes. ""
$       then
$           close lv_tc_in
$       endif
$       if lv_tc_what .eqs. "SEE" .and. .not. lv_tc_found
$       then
$           lv_tc_reason = "the response contains """ + p3 + """"
$           goto failed
$       endif
$       if lv_tc_what .eqs. "DONT_SEE" .and. lv_tc_found
$       then
$           lv_tc_reason = "the response does not contain """ + p3 + """"
$           goto failed
$       endif
$       return
$!
$a_redirect:
$       lv_tc_location = ""
$       lv_tc_at = f$locate("Location: ", lv_resp_headers)
$       if lv_tc_at .lt. f$length(lv_resp_headers)
$       then
$           lv_tc_location = f$element(0, lv_rs, f$extract(lv_tc_at + 10, -
                             f$length(lv_resp_headers), lv_resp_headers))
$       endif
$       if lv_resp_status .lt. 300 .or. lv_resp_status .gt. 399 .or. -
           (p3 .nes. "" .and. lv_tc_location .nes. p3)
$       then
$           lv_tc_reason = "the response redirects to " + p3 + " (status " + -
                           f$string(lv_resp_status) + ", Location " + -
                           lv_tc_location + ")"
$           goto failed
$       endif
$       return
$!
$a_header:
$       if f$locate(p3 + ": " + p4 + lv_rs, lv_resp_headers) .ge. -
           f$length(lv_resp_headers) .and. -
           .not. (f$edit(p3, "UPCASE") .eqs. "CONTENT-TYPE" .and. -
           lv_resp_type .eqs. p4)
$       then
$           lv_tc_reason = "the response has header " + p3 + ": " + p4
$           goto failed
$       endif
$       return
$!
$a_equals:
$       lv_tc_actual = ""
$       if f$type('p4') .nes. ""
$       then
$           lv_tc_actual = f$string('p4')
$       endif
$       if lv_tc_actual .nes. p3
$       then
$           lv_tc_reason = """" + lv_tc_actual + """ (" + p4 + -
                           ") equals """ + p3 + """"
$           goto failed
$       endif
$       return
$!
$a_true:
$       lv_tc_actual = 0
$       if f$type('p3') .nes. ""
$       then
$           lv_tc_actual = 'p3'
$       endif
$       if .not. lv_tc_actual
$       then
$           lv_tc_reason = p3 + " is true"
$           goto failed
$       endif
$       return
$!
$!+
$! Description:   Simulated HTTP requests and test assertions.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!     3-DEC-2026  0.0.1  Failures are reported by ARTISAN TEST, at the end.
$!-
