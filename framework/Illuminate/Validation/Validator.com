$!
$! Validator.com - Validate request input (Laravel's $request->validate()).
$!
$! Usage:  VALIDATE field "rule|rule:param|..." [field "rules" ...]
$!
$!      $       validate name  "required|string|max:50" -
$!                       email "required|email|unique:users,email"
$!
$! Up to four fields per call.  Values come from the request input.  When
$! every rule passes, VALIDATE returns success and each field's value is in
$! the global VALIDATED_field.  Otherwise it answers 422 Unprocessable
$! Content (JSON for JSON clients, else the view ERRORS.422) and exits
$! with LV_S_HALT, which unwinds the controller like Laravel's
$! ValidationException.  The errors are a collection in ERRORS (fields
$! FIELD and MESSAGE), so a view can @foreach (error in errors).
$!
$! Rules: required, nullable, string, integer, numeric, email, url, alpha,
$! alpha_num, min:n, max:n, in:a,b,..., confirmed, unique:table,column.
$! Without "required", an empty field skips its other rules.
$!
$! Locals use the LV_VD_ prefix so they never hide the caller's symbols.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       lv_vd_letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
$       lv_vd_digits = "0123456789"
$       lv_vd_errors = ""
$       lv_vd_first = ""
$       lv_vd_count = 0
$       lv_vd_json = ""
$       lv_vd_p = 0
$field_loop:
$       lv_vd_p = lv_vd_p + 1
$       if lv_vd_p .gt. 7
$       then
$           goto end_field_loop
$       endif
$       lv_vd_field = f$edit(p'lv_vd_p', "LOWERCASE,COLLAPSE")
$       lv_vd_p = lv_vd_p + 1
$       lv_vd_rules = p'lv_vd_p'
$       if lv_vd_field .eqs. ""
$       then
$           goto field_loop
$       endif
$       request input lv_vd_input 'lv_vd_field' ""
$       lv_vd_value = lv_vd_input
$       lv_vd_attribute = lv_vd_field
$       gosub underscores_to_spaces
$       lv_vd_numeric_rules = f$locate("integer", lv_vd_rules) .lt. -
           f$length(lv_vd_rules) .or. f$locate("numeric", lv_vd_rules) .lt. -
           f$length(lv_vd_rules)
$       lv_vd_required = f$locate("required", lv_vd_rules) .lt. -
                         f$length(lv_vd_rules)
$       lv_vd_field_messages = ""
$       if lv_vd_value .eqs. "" .and. .not. lv_vd_required
$       then
$           goto field_done
$       endif
$       lv_vd_r = 0
$rule_loop:
$       lv_vd_rule = f$element(lv_vd_r, "|", lv_vd_rules)
$       lv_vd_r = lv_vd_r + 1
$       if lv_vd_rule .eqs. "|"
$       then
$           goto field_done
$       endif
$       lv_vd_name = f$edit(f$element(0, ":", lv_vd_rule), "LOWERCASE,TRIM")
$       lv_vd_param = ""
$       if f$locate(":", lv_vd_rule) .lt. f$length(lv_vd_rule)
$       then
$           lv_vd_param = f$extract(f$locate(":", lv_vd_rule) + 1, -
                                    f$length(lv_vd_rule), lv_vd_rule)
$       endif
$       lv_vd_message = ""
$       lv_vd_known = "/required/nullable/string/integer/numeric/email/url/" + -
                      "alpha/alpha_num/min/max/in/confirmed/unique/"
$       if lv_vd_name .eqs. "" .or. -
           f$locate("/" + lv_vd_name + "/", lv_vd_known) .ge. -
           f$length(lv_vd_known)
$       then
$           goto rule_loop
$       endif
$       gosub r_'lv_vd_name'
$       if lv_vd_message .nes. ""
$       then
$           gosub add_error
$!
$!          A required field that is missing gets no further messages.
$!
$           if lv_vd_name .eqs. "required"
$           then
$               goto field_done
$           endif
$       endif
$       goto rule_loop
$field_done:
$       validated_'lv_vd_field' == lv_vd_value
$       if lv_vd_field_messages .nes. ""
$       then
$           if lv_vd_json .nes. ""
$           then
$               lv_vd_json = lv_vd_json + ","
$           endif
$           lv_vd_json = lv_vd_json + """" + lv_vd_field + """:[" + -
                         lv_vd_field_messages + "]"
$       endif
$       goto field_loop
$end_field_loop:
$       if lv_vd_count .eq. 0
$       then
$           goto exit
$       endif
$!
$! Failed: answer 422 and unwind.
$!
$       errors == lv_vd_errors
$       errors_fields == "field,message"
$       errors_count == lv_vd_count
$       lv_vd_summary = lv_vd_first
$       if lv_vd_count .gt. 1
$       then
$           lv_vd_summary = lv_vd_first + f$fao(" (and !UL more error!%S)", -
                            lv_vd_count - 1)
$       endif
$       request wants_json lv_vd_wants_json
$       response reset
$       lv_resp_status == 422
$       if lv_vd_wants_json
$       then
$           str json lv_vd_escaped lv_vd_summary
$           lv_vd_body = "{""message"":""" + lv_vd_escaped + """,""errors"":{" + -
                         lv_vd_json + "}}"
$           response json /raw=lv_vd_body /status=422
$       else
$           code = 422
$           message = lv_vd_summary
$           @laravel$illuminate:ViewFactory render errors.422
$           lv_resp_ready == 1
$       endif
$       status = lv_s_halt
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutines.
$! -------------------------------------------------------------------------
$underscores_to_spaces:
$       lv_vd_at = f$locate("_", lv_vd_attribute)
$       if lv_vd_at .lt. f$length(lv_vd_attribute)
$       then
$           lv_vd_attribute[lv_vd_at, 1] := " "
$           goto underscores_to_spaces
$       endif
$       return
$!
$! Record lv_vd_message for lv_vd_field.
$!
$add_error:
$       if lv_vd_count .gt. 0
$       then
$           lv_vd_errors = lv_vd_errors + lv_rs
$       endif
$       lv_vd_errors = lv_vd_errors + lv_vd_field + lv_us + lv_vd_message
$       if lv_vd_first .eqs. ""
$       then
$           lv_vd_first = lv_vd_message
$       endif
$       lv_vd_count = lv_vd_count + 1
$       str json lv_vd_escaped lv_vd_message
$       if lv_vd_field_messages .nes. ""
$       then
$           lv_vd_field_messages = lv_vd_field_messages + ","
$       endif
$       lv_vd_field_messages = lv_vd_field_messages + """" + lv_vd_escaped + """"
$       return
$!
$! Are all characters of lv_vd_value in lv_vd_allowed?  -> lv_vd_ok
$!
$only_characters:
$       lv_vd_ok = 1
$       lv_vd_k = 0
$chars_loop:
$       if .not. lv_vd_ok .or. lv_vd_k .ge. f$length(lv_vd_value)
$       then
$           return
$       endif
$       if f$locate(f$extract(lv_vd_k, 1, lv_vd_value), lv_vd_allowed) .ge. -
           f$length(lv_vd_allowed)
$       then
$           lv_vd_ok = 0
$       endif
$       lv_vd_k = lv_vd_k + 1
$       goto chars_loop
$!
$! -------------------------------------------------------------------------
$! Rules: each sets lv_vd_message when it fails.
$! -------------------------------------------------------------------------
$r_required:
$       if f$edit(lv_vd_value, "TRIM") .eqs. ""
$       then
$           lv_vd_message = "The " + lv_vd_attribute + " field is required."
$       endif
$       return
$!
$r_nullable:
$r_string:
$       return
$!
$r_integer:
$       lv_vd_allowed = lv_vd_digits + "-"
$       gosub only_characters
$       if .not. lv_vd_ok .or. lv_vd_value .eqs. "" .or. lv_vd_value .eqs. "-"
$       then
$           lv_vd_message = "The " + lv_vd_attribute + -
                            " field must be an integer."
$       endif
$       return
$!
$r_numeric:
$       lv_vd_allowed = lv_vd_digits + "-."
$       gosub only_characters
$       if .not. lv_vd_ok .or. lv_vd_value .eqs. ""
$       then
$           lv_vd_message = "The " + lv_vd_attribute + " field must be a number."
$       endif
$       return
$!
$r_email:
$       lv_vd_at = f$locate("@", lv_vd_value)
$       lv_vd_domain = f$extract(lv_vd_at + 1, f$length(lv_vd_value), -
                                 lv_vd_value)
$       if lv_vd_at .eq. 0 .or. lv_vd_at .ge. f$length(lv_vd_value) .or. -
           f$locate(".", lv_vd_domain) .ge. f$length(lv_vd_domain) .or. -
           f$locate(" ", lv_vd_value) .lt. f$length(lv_vd_value)
$       then
$           lv_vd_message = "The " + lv_vd_attribute + -
                            " field must be a valid email address."
$       endif
$       return
$!
$r_url:
$       if f$extract(0, 7, lv_vd_value) .nes. "http://" .and. -
           f$extract(0, 8, lv_vd_value) .nes. "https://"
$       then
$           lv_vd_message = "The " + lv_vd_attribute + -
                            " field must be a valid URL."
$       endif
$       return
$!
$r_alpha:
$       lv_vd_allowed = lv_vd_letters
$       gosub only_characters
$       if .not. lv_vd_ok
$       then
$           lv_vd_message = "The " + lv_vd_attribute + -
                            " field must only contain letters."
$       endif
$       return
$!
$r_alpha_num:
$       lv_vd_allowed = lv_vd_letters + lv_vd_digits
$       gosub only_characters
$       if .not. lv_vd_ok
$       then
$           lv_vd_message = "The " + lv_vd_attribute + -
                            " field must only contain letters and numbers."
$       endif
$       return
$!
$r_min:
$r_max:
$       lv_vd_limit = f$integer(lv_vd_param)
$       lv_vd_size = f$length(lv_vd_value)
$       lv_vd_unit = " characters"
$       if lv_vd_numeric_rules
$       then
$           lv_vd_size = f$integer(lv_vd_value)
$           lv_vd_unit = ""
$       endif
$       if lv_vd_name .eqs. "min" .and. lv_vd_size .lt. lv_vd_limit
$       then
$           lv_vd_message = "The " + lv_vd_attribute + " field must be at least " -
                            + f$string(lv_vd_limit) + lv_vd_unit + "."
$       endif
$       if lv_vd_name .eqs. "max" .and. lv_vd_size .gt. lv_vd_limit
$       then
$           lv_vd_message = "The " + lv_vd_attribute + -
                            " field must not be greater than " + -
                            f$string(lv_vd_limit) + lv_vd_unit + "."
$       endif
$       return
$!
$r_in:
$       if f$locate("," + lv_vd_value + ",", "," + lv_vd_param + ",") .ge. -
           f$length(lv_vd_param) + 2
$       then
$           lv_vd_message = "The selected " + lv_vd_attribute + " is invalid."
$       endif
$       return
$!
$r_confirmed:
$       lv_vd_confirmation = lv_vd_field + "_confirmation"
$       request input lv_vd_input 'lv_vd_confirmation' ""
$       if lv_vd_input .nes. lv_vd_value
$       then
$           lv_vd_message = "The " + lv_vd_attribute + -
                            " field confirmation does not match."
$       endif
$       return
$!
$r_unique:
$       lv_vd_table = f$element(0, ",", lv_vd_param)
$       lv_vd_column = f$element(1, ",", lv_vd_param)
$       if lv_vd_column .eqs. ","
$       then
$           lv_vd_column = lv_vd_field
$       endif
$       model where lv_vd_rows "table:''lv_vd_table'" 'lv_vd_column' -
            "''lv_vd_value'"
$       if lv_vd_rows_count .gt. 0
$       then
$           lv_vd_message = "The " + lv_vd_attribute + -
                            " has already been taken."
$       endif
$       return
$!
$!+
$! Description:   Request validation rules and 422 responses.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
