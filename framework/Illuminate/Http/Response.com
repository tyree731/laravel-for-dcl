$!
$! Response.com - Build and send the HTTP response (Laravel's Response).
$!
$! Usage (the "response", "redirect" and "abort" helpers):
$!
$!      RESPONSE MAKE content [/STATUS=n] [/TYPE=mime]
$!      RESPONSE JSON [key[=symbol] ...] [/STATUS=n]
$!      RESPONSE JSON /COLLECTION=symbol [/STATUS=n]
$!      RESPONSE JSON /RAW=symbol [/STATUS=n]
$!      RESPONSE HEADER name value
$!      RESPONSE STATUS n
$!      RESPONSE WRITE content          append to the body
$!      REDIRECT uri [/STATUS=n]        (RESPONSE REDIRECT)
$!      REDIRECT /ROUTE=name [param ...]
$!      REDIRECT /BACK
$!      ABORT code [message]            (RESPONSE ABORT)
$!
$!      $       response make "Hello, World" /type=text/plain
$!      $       response json name email /status=201
$!      $       redirect "/users"
$!      $       abort 404
$!
$! JSON takes symbol names: "response json name" sends {"name":"<value>"};
$! "id=user_id" renames.  Integers are sent as numbers.  A collection (see
$! MODEL.COM) becomes an array of objects.
$!
$! ABORT renders the view ERRORS.<code> (or JSON, when the client wants
$! JSON) and then exits with LV_S_HALT, an error-severity condition.  Like
$! a thrown exception, it unwinds every procedure level up to the HTTP
$! kernel, whose default ON ERROR action is to exit.
$!
$! The HTTP kernel uses BEGIN, SEND and FINISH.  The response is kept in
$! global symbols (LV_RESP_STATUS, LV_RESP_TYPE, LV_RESP_HEADERS,
$! LV_RESP_READY) and the body in the file LV_RESP_FILE, written through
$! the channel named by LV_OUT so that views can write directly to it.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       lv_argv = p1 + lv_us + p2 + lv_us + p3 + lv_us + p4 + lv_us + -
                  p5 + lv_us + p6 + lv_us + p7 + lv_us + p8
$       lv_argn = 1
$       lv_argq = "STATUS,TYPE,ROUTE,BACK,RAW,COLLECTION"
$       @laravel$illuminate:args
$       lv_rs_actions = "/BEGIN/MAKE/JSON/HEADER/STATUS/WRITE/REDIRECT/" + -
                        "ABORT/RESET/SEND/FINISH/"
$       lv_rs_action = f$edit(lv_arg_1, "UPCASE")
$       if lv_rs_action .eqs. "" .or. -
           f$locate("/" + lv_rs_action + "/", lv_rs_actions) .ge. -
           f$length(lv_rs_actions)
$       then
$           write sys$error "%LARAVEL-E-BADACTION, unknown RESPONSE action: ", p1
$           status = %X10000002
$           goto exit
$       endif
$       if f$type(lv_q_status) .nes. "" .and. lv_rs_action .nes. "ABORT"
$       then
$           lv_resp_status == f$integer(lv_q_status)
$       endif
$       if f$type(lv_q_type) .nes. ""
$       then
$           lv_resp_type == lv_q_type
$       endif
$       gosub 'lv_rs_action'
$exit:
$       @laravel$illuminate:args restore
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutines.
$! -------------------------------------------------------------------------
$!
$! Empty the body file and reopen it for writing.
$!
$reset_body:
$       if f$trnlnm("LV_BODY") .nes. ""
$       then
$           close lv_body
$       endif
$       file delete 'lv_resp_file'
$       open/write lv_body 'lv_resp_file'
$       lv_out == "LV_BODY"
$       return
$!
$! Write lv_rs_text to the body, one record per line.
$!
$write_lines:
$       lv_rs_k = 0
$write_loop:
$       lv_rs_line = f$element(lv_rs_k, lv_lf, lv_rs_text)
$       if lv_rs_line .eqs. lv_lf
$       then
$           return
$       endif
$       write lv_body lv_rs_line
$       lv_rs_k = lv_rs_k + 1
$       goto write_loop
$!
$! JSON-encode the value of the symbol named lv_rs_symbol into lv_rs_json.
$!
$json_value:
$       if f$type('lv_rs_symbol') .eqs. ""
$       then
$           lv_rs_json = "null"
$           return
$       endif
$       lv_rs_value = 'lv_rs_symbol'
$       if f$type(lv_rs_value) .eqs. "INTEGER"
$       then
$           lv_rs_json = f$string(lv_rs_value)
$           return
$       endif
$       gosub json_scalar
$       return
$!
$! JSON-encode the string lv_rs_value: digits-only values become numbers.
$!
$json_scalar:
$       lv_rs_digits = lv_rs_value
$       if f$extract(0, 1, lv_rs_digits) .eqs. "-"
$       then
$           lv_rs_digits = f$extract(1, f$length(lv_rs_digits), lv_rs_digits)
$       endif
$       lv_rs_is_number = lv_rs_digits .nes. "" .and. f$length(lv_rs_digits) -
                          .lt. 10
$       lv_rs_d = 0
$digit_loop:
$       if .not. lv_rs_is_number .or. lv_rs_d .ge. f$length(lv_rs_digits)
$       then
$           goto end_digit_loop
$       endif
$       if f$locate(f$extract(lv_rs_d, 1, lv_rs_digits), "0123456789") .ge. 10
$       then
$           lv_rs_is_number = 0
$       endif
$       lv_rs_d = lv_rs_d + 1
$       goto digit_loop
$end_digit_loop:
$       if lv_rs_is_number .and. (f$extract(0, 1, lv_rs_digits) .nes. "0" -
           .or. lv_rs_digits .eqs. "0")
$       then
$           lv_rs_json = lv_rs_value
$           return
$       endif
$       str json lv_rs_escaped lv_rs_value
$       lv_rs_json = """" + lv_rs_escaped + """"
$       return
$!
$! The reason phrase for lv_resp_status.
$!
$reason_phrase:
$       lv_rs_reasons = "|200 OK|201 Created|202 Accepted|204 No Content" + -
            "|301 Moved Permanently|302 Found|303 See Other" + -
            "|304 Not Modified|307 Temporary Redirect|308 Permanent Redirect" + -
            "|400 Bad Request|401 Unauthorized|403 Forbidden|404 Not Found" + -
            "|405 Method Not Allowed|419 Page Expired" + -
            "|422 Unprocessable Content|429 Too Many Requests" + -
            "|500 Internal Server Error|501 Not Implemented" + -
            "|503 Service Unavailable|"
$       lv_rs_code = f$string(lv_resp_status)
$       lv_rs_at = f$locate("|" + lv_rs_code + " ", lv_rs_reasons)
$       lv_rs_reason = "Unknown"
$       if lv_rs_at .lt. f$length(lv_rs_reasons)
$       then
$           lv_rs_reason = f$element(0, "|", f$extract(lv_rs_at + 5, 99, -
                                     lv_rs_reasons))
$       endif
$       return
$!
$! -------------------------------------------------------------------------
$! BEGIN: a fresh response for a new request.
$! -------------------------------------------------------------------------
$BEGIN:
$       lv_resp_status == 200
$       lv_resp_type == "text/html; charset=UTF-8"
$       lv_resp_headers == ""
$       lv_resp_ready == 0
$       lv_resp_file == "LARAVEL$APP:[STORAGE.FRAMEWORK.CACHE]RESPONSE_" + -
                        f$unique() + ".TMP"
$       gosub reset_body
$       return
$!
$MAKE:
$       gosub reset_body
$       lv_rs_text = lv_arg_2
$       gosub write_lines
$       lv_resp_ready == 1
$       return
$!
$WRITE:
$       lv_rs_text = lv_arg_2
$       gosub write_lines
$       return
$!
$STATUS:
$       lv_resp_status == f$integer(lv_arg_2)
$       return
$!
$HEADER:
$       lv_resp_headers == lv_resp_headers + lv_arg_2 + ": " + lv_arg_3 + lv_rs
$       return
$!
$RESET:
$       gosub reset_body
$       lv_resp_ready == 0
$       return
$!
$JSON:
$       gosub reset_body
$       lv_resp_type == "application/json"
$       lv_resp_ready == 1
$       if f$type(lv_q_raw) .nes. ""
$       then
$           lv_rs_symbol = lv_q_raw
$           write lv_body 'lv_rs_symbol'
$           return
$       endif
$       if f$type(lv_q_collection) .nes. ""
$       then
$           gosub json_collection
$           return
$       endif
$       lv_rs_doc = "{"
$       lv_rs_i = 2
$json_loop:
$       if lv_rs_i .gt. lv_argc
$       then
$           goto end_json_loop
$       endif
$       lv_rs_pair = lv_arg_'lv_rs_i'
$       lv_rs_i = lv_rs_i + 1
$       lv_rs_key = f$edit(f$element(0, "=", lv_rs_pair), "LOWERCASE")
$       lv_rs_symbol = f$element(1, "=", lv_rs_pair)
$       if lv_rs_symbol .eqs. "="
$       then
$           lv_rs_symbol = lv_rs_key
$       endif
$       gosub json_value
$       if lv_rs_doc .nes. "{"
$       then
$           lv_rs_doc = lv_rs_doc + ","
$       endif
$       lv_rs_doc = lv_rs_doc + """" + lv_rs_key + """:" + lv_rs_json
$       goto json_loop
$end_json_loop:
$       write lv_body lv_rs_doc + "}"
$       return
$!
$! A collection: records separated by LV_RS, fields by LV_US, field names
$! in the symbol <collection>_FIELDS.  Written one object per record.
$!
$json_collection:
$       lv_rs_name = lv_q_collection
$       lv_rs_records = 'lv_rs_name'
$       lv_rs_fields = 'lv_rs_name'_fields
$       write lv_body "["
$       lv_rs_r = 0
$record_loop:
$       lv_rs_record = f$element(lv_rs_r, lv_rs, lv_rs_records)
$       if lv_rs_record .eqs. lv_rs .or. lv_rs_records .eqs. ""
$       then
$           goto end_record_loop
$       endif
$       lv_rs_doc = "{"
$       lv_rs_f = 0
$field_loop:
$       lv_rs_key = f$element(lv_rs_f, ",", lv_rs_fields)
$       if lv_rs_key .eqs. ","
$       then
$           goto end_field_loop
$       endif
$       lv_rs_value = f$element(lv_rs_f, lv_us, lv_rs_record)
$       if lv_rs_value .eqs. lv_us
$       then
$           lv_rs_value = ""
$       endif
$       gosub json_scalar
$       if lv_rs_doc .nes. "{"
$       then
$           lv_rs_doc = lv_rs_doc + ","
$       endif
$       lv_rs_doc = lv_rs_doc + """" + f$edit(lv_rs_key, "LOWERCASE") + -
                    """:" + lv_rs_json
$       lv_rs_f = lv_rs_f + 1
$       goto field_loop
$end_field_loop:
$       lv_rs_r = lv_rs_r + 1
$       lv_rs_sep = ","
$       if f$element(lv_rs_r, lv_rs, lv_rs_records) .eqs. lv_rs
$       then
$           lv_rs_sep = ""
$       endif
$       write lv_body "  " + lv_rs_doc + "}" + lv_rs_sep
$       goto record_loop
$end_record_loop:
$       write lv_body "]"
$       return
$!
$REDIRECT:
$       lv_rs_to = lv_arg_2
$       if f$type(lv_q_back) .nes. ""
$       then
$           request header lv_rs_referer "Referer" "/"
$           lv_rs_to = lv_rs_referer
$       endif
$       if f$type(lv_q_route) .nes. ""
$       then
$           lv_rs_route = lv_q_route
$           route url lv_rs_url 'lv_rs_route' "''lv_arg_2'" "''lv_arg_3'" -
                "''lv_arg_4'" "''lv_arg_5'"
$           lv_rs_to = lv_rs_url
$       endif
$       if f$type(lv_q_status) .eqs. ""
$       then
$           lv_resp_status == 302
$       endif
$       gosub reset_body
$       lv_resp_headers == lv_resp_headers + "Location: " + lv_rs_to + lv_rs
$       lv_resp_ready == 1
$       return
$!
$! -------------------------------------------------------------------------
$! ABORT: render an error response and unwind to the kernel.
$! -------------------------------------------------------------------------
$ABORT:
$       lv_resp_status == f$integer(lv_arg_2)
$       gosub reason_phrase
$       message = lv_rs_reason
$       if lv_arg_3 .nes. ""
$       then
$           message = lv_arg_3
$       endif
$       code = lv_resp_status
$       gosub reset_body
$       request wants_json lv_rs_wants_json
$       if lv_rs_wants_json
$       then
$           lv_resp_type == "application/json"
$           str json lv_rs_escaped message
$           write lv_body "{""message"":""" + lv_rs_escaped + """}"
$       else
$           lv_resp_type == "text/html; charset=UTF-8"
$           lv_rs_name = "errors." + f$string(code)
$           lv_rs_spec = "LARAVEL$VIEWS:[ERRORS]" + f$string(code) + ".BLADE"
$           file exists lv_rs_found 'lv_rs_spec'
$           if lv_rs_found .eqs. ""
$           then
$               lv_rs_name = "errors.minimal"
$           endif
$           file exists lv_rs_found "LARAVEL$VIEWS:[ERRORS]MINIMAL.BLADE"
$           if lv_rs_found .nes. ""
$           then
$               @laravel$illuminate:ViewFactory render 'lv_rs_name'
$           else
$               str html lv_rs_escaped message
$               write lv_body f$string(code) + " | " + lv_rs_escaped
$           endif
$       endif
$       lv_resp_ready == 1
$       status = lv_s_halt
$       return
$!
$! -------------------------------------------------------------------------
$! SEND: write the status line, headers and body to the client.
$! -------------------------------------------------------------------------
$SEND:
$       if f$trnlnm("LV_BODY") .nes. ""
$       then
$           close lv_body
$       endif
$       if lv_req_source .eqs. "SIMULATED"
$       then
$           return
$       endif
$       gosub reason_phrase
$       write lv_net "HTTP/1.1 " + f$string(lv_resp_status) + " " + lv_rs_reason
$       write lv_net "Content-Type: " + lv_resp_type
$       write lv_net "Server: Laravel-for-DCL/" + lv_version + " (OpenVMS)"
$       write lv_net "X-Powered-By: Laravel for DCL"
$       write lv_net "Connection: close"
$       lv_rs_h = 0
$header_loop:
$       lv_rs_header = f$element(lv_rs_h, lv_rs, lv_resp_headers)
$       if lv_rs_header .eqs. lv_rs .or. lv_rs_header .eqs. ""
$       then
$           goto end_header_loop
$       endif
$       write lv_net lv_rs_header
$       lv_rs_h = lv_rs_h + 1
$       goto header_loop
$end_header_loop:
$       write lv_net ""
$       if lv_req_method .eqs. "HEAD"
$       then
$           return
$       endif
$       open/read/error=end_body_loop lv_body_in 'lv_resp_file'
$body_loop:
$       read/end_of_file=end_body_loop lv_body_in lv_rs_line
$       write lv_net lv_rs_line
$       goto body_loop
$end_body_loop:
$       if f$trnlnm("LV_BODY_IN") .nes. ""
$       then
$           close lv_body_in
$       endif
$       return
$!
$FINISH:
$       if f$trnlnm("LV_BODY") .nes. ""
$       then
$           close lv_body
$       endif
$       file exists lv_rs_found 'lv_resp_file'
$       if lv_rs_found .eqs. ""
$       then
$           return
$       endif
$!
$!      A test keeps the body for its assertions.
$!
$       if lv_req_source .eqs. "SIMULATED"
$       then
$           file delete 'lv_test_body'
$           rename/nolog 'lv_resp_file' 'lv_test_body'
$           return
$       endif
$       delete/nolog 'lv_resp_file';*
$       return
$!
$!+
$! Description:   Builds HTTP responses and writes them to the network.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
