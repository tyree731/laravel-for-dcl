$!
$! Request.com - The incoming HTTP request (Laravel's Request).
$!
$! Usage (the "request" helper; results go to the GLOBAL result-symbol):
$!
$!      REQUEST METHOD out              GET, POST, ...
$!      REQUEST PATH out                "/users/42" (no query string)
$!      REQUEST URL out                 path plus query string
$!      REQUEST INPUT out name [def]    query string or form field
$!      REQUEST HAS out name            "TRUE" or "FALSE"
$!      REQUEST ALL out                 every input as "a=1&b=2"
$!      REQUEST HEADER out name [def]   request header ("Content-Type")
$!      REQUEST BODY out                the raw request body
$!      REQUEST IS out pattern          path matches a wildcard ("admin*")
$!      REQUEST WANTS_JSON out          the client accepts JSON
$!
$!      $       request input name "name" "Guest"
$!      $       write sys$output "Hello, " + name
$!
$! The HTTP kernel calls REQUEST CAPTURE once per request.  It reads the
$! request from the network channel LV_NET (opened on SYS$NET), or, when
$! LV_REQ_SOURCE is "SIMULATED", from the LV_SIM_ symbols set by tests:
$!
$!      LV_REQ_METHOD   LV_REQ_URI     LV_REQ_PATH    LV_REQ_QUERY
$!      LV_REQ_BODY     LV_REQ_PROTOCOL
$!      LV_REQ_H_name   one per header ("-" becomes "_"); LV_REQ_HEADERS
$!      LV_REQ_IN_name  one per input field;                LV_REQ_INPUTS
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       lv_rq_actions = "/CAPTURE/METHOD/PATH/URL/INPUT/HAS/ALL/HEADER/" + -
                        "BODY/IS/WANTS_JSON/"
$       lv_rq_action = f$edit(p1, "UPCASE,TRIM")
$       if lv_rq_action .eqs. "" .or. -
           f$locate("/" + lv_rq_action + "/", lv_rq_actions) .ge. -
           f$length(lv_rq_actions)
$       then
$           write sys$error "%LARAVEL-E-BADACTION, unknown REQUEST action: ", p1
$           status = %X10000002
$           goto exit
$       endif
$       lv_rq_out = p2
$       gosub 'lv_rq_action'
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: make lv_rq_name a valid symbol suffix (upper case;
$! anything but letters and digits becomes "_").
$! -------------------------------------------------------------------------
$symbol_name:
$       lv_rq_valid = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
$       lv_rq_upper = f$edit(lv_rq_name, "UPCASE,COLLAPSE")
$       lv_rq_name = ""
$       lv_rq_k = 0
$name_loop:
$       if lv_rq_k .ge. f$length(lv_rq_upper)
$       then
$           return
$       endif
$       lv_rq_char = f$extract(lv_rq_k, 1, lv_rq_upper)
$       if f$locate(lv_rq_char, lv_rq_valid) .ge. f$length(lv_rq_valid)
$       then
$           lv_rq_char = "_"
$       endif
$       lv_rq_name = lv_rq_name + lv_rq_char
$       lv_rq_k = lv_rq_k + 1
$       goto name_loop
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: add the "a=1&b=2" pairs in lv_rq_pairs to the input.
$! -------------------------------------------------------------------------
$parse_pairs:
$       lv_rq_i = 0
$pairs_loop:
$       lv_rq_pair = f$element(lv_rq_i, "&", lv_rq_pairs)
$       lv_rq_i = lv_rq_i + 1
$       if lv_rq_pair .eqs. "&"
$       then
$           return
$       endif
$       if lv_rq_pair .eqs. ""
$       then
$           goto pairs_loop
$       endif
$       lv_rq_raw = f$element(0, "=", lv_rq_pair)
$       str url_decode lv_rq_decoded lv_rq_raw
$       lv_rq_name = lv_rq_decoded
$       gosub symbol_name
$       lv_rq_raw = ""
$       if f$locate("=", lv_rq_pair) .lt. f$length(lv_rq_pair)
$       then
$           lv_rq_raw = f$extract(f$locate("=", lv_rq_pair) + 1, -
                                  f$length(lv_rq_pair), lv_rq_pair)
$       endif
$       str url_decode lv_rq_decoded lv_rq_raw
$       if f$type(lv_req_in_'lv_rq_name') .eqs. ""
$       then
$           lv_req_inputs == lv_req_inputs + lv_rq_name + ","
$       endif
$       lv_req_in_'lv_rq_name' == lv_rq_decoded
$       goto pairs_loop
$!
$!
$! Delete the global lv_rq_prefix<name> for each name in lv_rq_list.
$!
$forget:
$       lv_rq_i = 0
$forget_loop:
$       lv_rq_name = f$element(lv_rq_i, ",", lv_rq_list)
$       lv_rq_i = lv_rq_i + 1
$       if lv_rq_name .eqs. "," .or. lv_rq_name .eqs. ""
$       then
$           return
$       endif
$       lv_rq_symbol = lv_rq_prefix + lv_rq_name
$       if f$type('lv_rq_symbol') .nes. ""
$       then
$           delete/symbol/global 'lv_rq_symbol'
$       endif
$       goto forget_loop
$!
$! -------------------------------------------------------------------------
$! CAPTURE: read and parse the request.
$! -------------------------------------------------------------------------
$CAPTURE:
$!
$!      Forget the previous request's inputs and headers first: a test
$!      sends many requests through one process.
$!
$       if f$type(lv_req_inputs) .nes. ""
$       then
$           lv_rq_list = lv_req_inputs
$           lv_rq_prefix = "LV_REQ_IN_"
$           gosub forget
$       endif
$       if f$type(lv_req_headers) .nes. ""
$       then
$           lv_rq_list = lv_req_headers
$           lv_rq_prefix = "LV_REQ_H_"
$           gosub forget
$       endif
$       lv_req_headers == ""
$       lv_req_inputs == ""
$       lv_req_body == ""
$       if lv_req_source .eqs. "SIMULATED"
$       then
$           lv_rq_line = lv_sim_method + " " + lv_sim_uri + " HTTP/1.1"
$       else
$           read/time_out=30/end_of_file=capture_failed/error=capture_failed -
                lv_net lv_rq_line
$       endif
$       lv_req_method == f$edit(f$element(0, " ", lv_rq_line), "UPCASE")
$       lv_req_uri == f$element(1, " ", lv_rq_line)
$       lv_req_protocol == f$element(2, " ", lv_rq_line)
$       if lv_req_uri .eqs. " " .or. lv_req_uri .eqs. ""
$       then
$           lv_req_uri == "/"
$       endif
$!
$!      Headers: "Name: value" lines up to the first empty line.
$!
$       lv_rq_h = 0
$header_loop:
$       if lv_req_source .eqs. "SIMULATED"
$       then
$           lv_rq_line = f$element(lv_rq_h, lv_rs, lv_sim_headers)
$           lv_rq_h = lv_rq_h + 1
$           if lv_rq_line .eqs. lv_rs
$           then
$               lv_rq_line = ""
$           endif
$       else
$           read/time_out=30/end_of_file=end_header_loop/error=end_header_loop -
                lv_net lv_rq_line
$       endif
$       if lv_rq_line .eqs. ""
$       then
$           goto end_header_loop
$       endif
$       lv_rq_colon = f$locate(":", lv_rq_line)
$       lv_rq_name = f$extract(0, lv_rq_colon, lv_rq_line)
$       gosub symbol_name
$       if f$type(lv_req_h_'lv_rq_name') .eqs. ""
$       then
$           lv_req_headers == lv_req_headers + lv_rq_name + ","
$       endif
$       lv_req_h_'lv_rq_name' == f$edit(f$extract(lv_rq_colon + 1, -
                                    f$length(lv_rq_line), lv_rq_line), "TRIM")
$       goto header_loop
$end_header_loop:
$!
$!      Body: exactly Content-Length characters.  A network READ returns
$!      what has arrived when no line terminator follows, so a form body
$!      without a trailing newline is read in full.
$!
$       lv_rq_length = 0
$       if f$type(lv_req_h_content_length) .nes. ""
$       then
$           lv_rq_length = f$integer(lv_req_h_content_length)
$       endif
$       if lv_req_source .eqs. "SIMULATED"
$       then
$           lv_req_body == lv_sim_body
$           goto end_body_loop
$       endif
$body_loop:
$       if f$length(lv_req_body) .ge. lv_rq_length
$       then
$           goto end_body_loop
$       endif
$       read/time_out=10/end_of_file=end_body_loop/error=end_body_loop -
            lv_net lv_rq_line
$       if lv_req_body .nes. ""
$       then
$           lv_req_body == lv_req_body + lv_lf
$       endif
$       lv_req_body == lv_req_body + lv_rq_line
$       goto body_loop
$end_body_loop:
$!
$!      Split the URI and collect the input: query string first, then a
$!      form-encoded body.
$!
$       lv_rq_q = f$locate("?", lv_req_uri)
$       lv_req_query == f$extract(lv_rq_q + 1, f$length(lv_req_uri), lv_req_uri)
$       lv_rq_raw = f$extract(0, lv_rq_q, lv_req_uri)
$       str url_decode lv_rq_decoded lv_rq_raw
$       lv_rq_path = lv_rq_decoded
$       if f$extract(0, 1, lv_rq_path) .nes. "/"
$       then
$           lv_rq_path = "/" + lv_rq_path
$       endif
$       if f$length(lv_rq_path) .gt. 1 .and. -
           f$extract(f$length(lv_rq_path), 1, " " + lv_rq_path) .eqs. "/"
$       then
$           lv_rq_path = f$extract(0, f$length(lv_rq_path) - 1, lv_rq_path)
$       endif
$       lv_req_path == lv_rq_path
$       lv_rq_pairs = lv_req_query
$       gosub parse_pairs
$       lv_rq_type = ""
$       if f$type(lv_req_h_content_type) .nes. ""
$       then
$           lv_rq_type = f$edit(lv_req_h_content_type, "LOWERCASE")
$       endif
$       if f$locate("application/x-www-form-urlencoded", lv_rq_type) .lt. -
           f$length(lv_rq_type)
$       then
$           lv_rq_pairs = lv_req_body
$           gosub parse_pairs
$       endif
$!
$!      HTML forms cannot send PUT, PATCH or DELETE: honor a "_method"
$!      field on POST, like Laravel's method spoofing.
$!
$       if lv_req_method .eqs. "POST" .and. f$type(lv_req_in__method) .nes. ""
$       then
$           lv_req_method == f$edit(lv_req_in__method, "UPCASE,TRIM")
$       endif
$       return
$capture_failed:
$       lv_req_method == ""
$       lv_req_uri == ""
$       lv_req_path == ""
$       lv_req_query == ""
$       status = %X10000002
$       return
$!
$METHOD:
$       'lv_rq_out' == lv_req_method
$       return
$!
$PATH:
$       'lv_rq_out' == lv_req_path
$       return
$!
$URL:
$       lv_rq_value = lv_req_path
$       if lv_req_query .nes. ""
$       then
$           lv_rq_value = lv_rq_value + "?" + lv_req_query
$       endif
$       'lv_rq_out' == lv_rq_value
$       return
$!
$INPUT:
$       lv_rq_name = p3
$       gosub symbol_name
$       lv_rq_value = p4
$       if f$type(lv_req_in_'lv_rq_name') .nes. ""
$       then
$           lv_rq_value = lv_req_in_'lv_rq_name'
$       endif
$       'lv_rq_out' == lv_rq_value
$       return
$!
$HAS:
$       lv_rq_name = p3
$       gosub symbol_name
$       lv_rq_value = "FALSE"
$       if f$type(lv_req_in_'lv_rq_name') .nes. ""
$       then
$           lv_rq_value = "TRUE"
$       endif
$       'lv_rq_out' == lv_rq_value
$       return
$!
$ALL:
$       lv_rq_value = ""
$       lv_rq_i = 0
$all_loop:
$       lv_rq_name = f$element(lv_rq_i, ",", lv_req_inputs)
$       lv_rq_i = lv_rq_i + 1
$       if lv_rq_name .eqs. "," .or. lv_rq_name .eqs. ""
$       then
$           'lv_rq_out' == lv_rq_value
$           return
$       endif
$       if lv_rq_value .nes. ""
$       then
$           lv_rq_value = lv_rq_value + "&"
$       endif
$       lv_rq_field = lv_req_in_'lv_rq_name'
$       str url_encode lv_rq_encoded lv_rq_field
$       lv_rq_value = lv_rq_value + f$edit(lv_rq_name, "LOWERCASE") + "=" + -
                      lv_rq_encoded
$       goto all_loop
$!
$HEADER:
$       lv_rq_name = p3
$       gosub symbol_name
$       lv_rq_value = p4
$       if f$type(lv_req_h_'lv_rq_name') .nes. ""
$       then
$           lv_rq_value = lv_req_h_'lv_rq_name'
$       endif
$       'lv_rq_out' == lv_rq_value
$       return
$!
$BODY:
$       'lv_rq_out' == lv_req_body
$       return
$!
$IS:
$       lv_rq_pattern = p3
$       if f$extract(0, 1, lv_rq_pattern) .nes. "/"
$       then
$           lv_rq_pattern = "/" + lv_rq_pattern
$       endif
$       lv_rq_value = "FALSE"
$       if f$match_wild(lv_req_path, lv_rq_pattern)
$       then
$           lv_rq_value = "TRUE"
$       endif
$       'lv_rq_out' == lv_rq_value
$       return
$!
$WANTS_JSON:
$       lv_rq_value = "FALSE"
$       lv_rq_accept = ""
$       if f$type(lv_req_h_accept) .nes. ""
$       then
$           lv_rq_accept = f$edit(lv_req_h_accept, "LOWERCASE")
$       endif
$       if f$locate("json", lv_rq_accept) .lt. f$length(lv_rq_accept)
$       then
$           lv_rq_value = "TRUE"
$       endif
$       'lv_rq_out' == lv_rq_value
$       return
$!
$!+
$! Description:   Parses the HTTP request and answers questions about it.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
