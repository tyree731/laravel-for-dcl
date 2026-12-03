$!
$! Str.com - String helpers (Laravel's Str facade).
$!
$! Usage:  STR function result-symbol subject-symbol [argument ...]
$!
$! The subject is passed by NAME, so values holding quotes, apostrophes or
$! commas travel safely.  The result is stored in the GLOBAL symbol named
$! by result-symbol.  Examples:
$!
$!      $       title = "Hello DCL World"
$!      $       str slug slug title             ! slug == "hello-dcl-world"
$!      $       str replace out title "DCL" "VMS"
$!      $       str limit short title 5         ! short == "Hello..."
$!
$! Functions:
$!      REPLACE out subj search with    replace every occurrence
$!      HTML out subj                   escape & < > " ' for HTML output
$!      JSON out subj                   escape for a JSON string literal
$!      URL_ENCODE out subj             percent-encode (RFC 3986)
$!      URL_DECODE out subj             decode %XX and "+"
$!      LOWER / UPPER out subj          change case
$!      STUDLY out subj                 user_profile -> UserProfile
$!      SNAKE out subj                  UserProfile -> user_profile
$!      SLUG out subj                   "Hello World!" -> hello-world
$!      LIMIT out subj n [end]          truncate to n characters + "..."
$!      CONTAINS out subj needle        "TRUE" or "FALSE"
$!      STARTS_WITH out subj prefix     "TRUE" or "FALSE"
$!      ENDS_WITH out subj suffix       "TRUE" or "FALSE"
$!      RANDOM out length               random hexadecimal string
$!      DCL_QUOTE out subj              a DCL string literal ("...") that
$!                                      reproduces subj exactly when it is
$!                                      written into a command procedure
$!
$! Locals use the LV_S_ prefix so they never hide the caller's symbols.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       lv_s_functions = "/REPLACE/HTML/JSON/URL_ENCODE/URL_DECODE/LOWER/" + -
                         "UPPER/STUDLY/SNAKE/SLUG/LIMIT/CONTAINS/" + -
                         "STARTS_WITH/ENDS_WITH/RANDOM/DCL_QUOTE/"
$       lv_s_function = f$edit(p1, "UPCASE,TRIM")
$       if lv_s_function .eqs. "" .or. -
           f$locate("/" + lv_s_function + "/", lv_s_functions) .ge. -
           f$length(lv_s_functions)
$       then
$           write sys$error "%LARAVEL-E-BADFUNC, unknown STR function: ", p1
$           status = %X10000002
$           goto exit
$       endif
$       lv_s_out = p2
$       lv_s_subject = ""
$       if p3 .nes. "" .and. lv_s_function .nes. "RANDOM"
$       then
$           if f$type('p3') .nes. ""
$           then
$               lv_s_subject = 'p3'
$           endif
$       endif
$       lv_s_subject = f$string(lv_s_subject)
$       gosub 'lv_s_function'
$       'lv_s_out' == lv_s_result
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: replace every lv_s_search in lv_s_text with
$! lv_s_with, leaving the result in lv_s_text.
$! -------------------------------------------------------------------------
$replace_all:
$       lv_s_done = ""
$       lv_s_slen = f$length(lv_s_search)
$       if lv_s_slen .eq. 0
$       then
$           return
$       endif
$replace_loop:
$       lv_s_pos = f$locate(lv_s_search, lv_s_text)
$       if lv_s_pos .ge. f$length(lv_s_text)
$       then
$           goto end_replace_loop
$       endif
$       lv_s_done = lv_s_done + f$extract(0, lv_s_pos, lv_s_text) + lv_s_with
$       lv_s_text = f$extract(lv_s_pos + lv_s_slen, f$length(lv_s_text), -
                              lv_s_text)
$       goto replace_loop
$end_replace_loop:
$       lv_s_text = lv_s_done + lv_s_text
$       return
$!
$REPLACE:
$       lv_s_text = lv_s_subject
$       lv_s_search = p4
$       lv_s_with = p5
$       gosub replace_all
$       lv_s_result = lv_s_text
$       return
$!
$HTML:
$       lv_s_text = lv_s_subject
$       lv_s_search = "&"
$       lv_s_with = "&amp;"
$       gosub replace_all
$       lv_s_search = "<"
$       lv_s_with = "&lt;"
$       gosub replace_all
$       lv_s_search = ">"
$       lv_s_with = "&gt;"
$       gosub replace_all
$       lv_s_search = """"
$       lv_s_with = "&quot;"
$       gosub replace_all
$       lv_s_search = "'"
$       lv_s_with = "&#039;"
$       gosub replace_all
$       lv_s_result = lv_s_text
$       return
$!
$JSON:
$       lv_s_text = lv_s_subject
$       lv_s_search = "\"
$       lv_s_with = "\\"
$       gosub replace_all
$       lv_s_search = """"
$       lv_s_with = "\"""
$       gosub replace_all
$       lv_s_search = " "
$       lv_s_search[0,8] = 9
$       lv_s_with = "\t"
$       gosub replace_all
$       lv_s_search = " "
$       lv_s_search[0,8] = 13
$       lv_s_with = "\r"
$       gosub replace_all
$       lv_s_search = " "
$       lv_s_search[0,8] = 10
$       lv_s_with = "\n"
$       gosub replace_all
$       lv_s_result = lv_s_text
$       return
$!
$URL_ENCODE:
$       lv_s_keep = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz" + -
                    "0123456789-_.~"
$       lv_s_result = ""
$       lv_s_i = 0
$encode_loop:
$       if lv_s_i .ge. f$length(lv_s_subject)
$       then
$           return
$       endif
$       lv_s_char = f$extract(lv_s_i, 1, lv_s_subject)
$       if f$locate(lv_s_char, lv_s_keep) .lt. f$length(lv_s_keep)
$       then
$           lv_s_result = lv_s_result + lv_s_char
$       else
$           lv_s_result = lv_s_result + "%" + -
                          f$fao("!2XL", f$cvui(0, 8, lv_s_char))
$       endif
$       lv_s_i = lv_s_i + 1
$       goto encode_loop
$!
$URL_DECODE:
$       lv_s_text = lv_s_subject
$       lv_s_search = "+"
$       lv_s_with = " "
$       gosub replace_all
$       lv_s_result = ""
$decode_loop:
$       lv_s_pos = f$locate("%", lv_s_text)
$       if lv_s_pos .ge. f$length(lv_s_text)
$       then
$           lv_s_result = lv_s_result + lv_s_text
$           return
$       endif
$       lv_s_hex = f$extract(lv_s_pos + 1, 2, lv_s_text)
$       lv_s_char = "%"
$       lv_s_skip = 1
$       if f$length(lv_s_hex) .eq. 2 .and. -
           f$edit(lv_s_hex, "UPCASE") - "0" - "1" - "2" - "3" - "4" - "5" - -
           "6" - "7" - "8" - "9" - "A" - "B" - "C" - "D" - "E" - "F" .eqs. ""
$       then
$           lv_s_char[0,8] = f$integer("%X" + lv_s_hex)
$           lv_s_skip = 3
$       endif
$       lv_s_result = lv_s_result + f$extract(0, lv_s_pos, lv_s_text) + -
                      lv_s_char
$       lv_s_text = f$extract(lv_s_pos + lv_s_skip, f$length(lv_s_text), -
                              lv_s_text)
$       goto decode_loop
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: change the case of lv_s_text to lv_s_case (UPCASE
$! or LOWERCASE).  F$EDIT never edits text between quotation marks, so the
$! text is converted one quote-delimited piece at a time.
$! -------------------------------------------------------------------------
$change_case:
$       lv_s_done = ""
$       lv_s_k = 0
$case_loop:
$       lv_s_piece = f$element(lv_s_k, """", lv_s_text)
$       if lv_s_piece .eqs. """"
$       then
$           lv_s_text = lv_s_done
$           return
$       endif
$       if lv_s_k .gt. 0
$       then
$           lv_s_done = lv_s_done + """"
$       endif
$       lv_s_done = lv_s_done + f$edit(lv_s_piece, lv_s_case)
$       lv_s_k = lv_s_k + 1
$       goto case_loop
$!
$LOWER:
$       lv_s_text = lv_s_subject
$       lv_s_case = "LOWERCASE"
$       gosub change_case
$       lv_s_result = lv_s_text
$       return
$!
$UPPER:
$       lv_s_text = lv_s_subject
$       lv_s_case = "UPCASE"
$       gosub change_case
$       lv_s_result = lv_s_text
$       return
$!
$STUDLY:
$       lv_s_result = ""
$       lv_s_upper_next = 1
$       lv_s_i = 0
$studly_loop:
$       if lv_s_i .ge. f$length(lv_s_subject)
$       then
$           return
$       endif
$       lv_s_char = f$extract(lv_s_i, 1, lv_s_subject)
$       lv_s_i = lv_s_i + 1
$       if lv_s_char .eqs. "_" .or. lv_s_char .eqs. "-" .or. -
           lv_s_char .eqs. " " .or. lv_s_char .eqs. "."
$       then
$           lv_s_upper_next = 1
$           goto studly_loop
$       endif
$       if lv_s_upper_next
$       then
$           lv_s_char = f$edit(lv_s_char, "UPCASE")
$       endif
$       lv_s_upper_next = 0
$       lv_s_result = lv_s_result + lv_s_char
$       goto studly_loop
$!
$SNAKE:
$       lv_s_result = ""
$       lv_s_i = 0
$snake_loop:
$       if lv_s_i .ge. f$length(lv_s_subject)
$       then
$           return
$       endif
$       lv_s_char = f$extract(lv_s_i, 1, lv_s_subject)
$       lv_s_lower = f$edit(lv_s_char, "LOWERCASE")
$       if lv_s_char .nes. lv_s_lower .and. lv_s_i .gt. 0
$       then
$           lv_s_result = lv_s_result + "_"
$       endif
$       if lv_s_char .eqs. "-" .or. lv_s_char .eqs. " "
$       then
$           lv_s_lower = "_"
$       endif
$       lv_s_result = lv_s_result + lv_s_lower
$       lv_s_i = lv_s_i + 1
$       goto snake_loop
$!
$SLUG:
$       lv_s_keep = "abcdefghijklmnopqrstuvwxyz0123456789"
$       lv_s_text = lv_s_subject
$       lv_s_case = "LOWERCASE"
$       gosub change_case
$       lv_s_result = ""
$       lv_s_i = 0
$slug_loop:
$       if lv_s_i .ge. f$length(lv_s_text)
$       then
$           goto end_slug_loop
$       endif
$       lv_s_char = f$extract(lv_s_i, 1, lv_s_text)
$       lv_s_i = lv_s_i + 1
$       if lv_s_char .eqs. "'"
$       then
$!
$!          Apostrophes vanish, as in Laravel: "It's" gives "its".
$!
$           goto slug_loop
$       endif
$       if f$locate(lv_s_char, lv_s_keep) .lt. f$length(lv_s_keep)
$       then
$           lv_s_result = lv_s_result + lv_s_char
$           goto slug_loop
$       endif
$       if lv_s_result .nes. "" .and. -
           f$extract(f$length(lv_s_result), 1, " " + lv_s_result) .nes. "-"
$       then
$           lv_s_result = lv_s_result + "-"
$       endif
$       goto slug_loop
$end_slug_loop:
$       if f$extract(f$length(lv_s_result), 1, " " + lv_s_result) .eqs. "-"
$       then
$           lv_s_result = f$extract(0, f$length(lv_s_result) - 1, lv_s_result)
$       endif
$       return
$!
$LIMIT:
$       lv_s_limit = f$integer(p4)
$       lv_s_end = "..."
$       if p5 .nes. ""
$       then
$           lv_s_end = p5
$       endif
$       lv_s_result = lv_s_subject
$       if f$length(lv_s_subject) .gt. lv_s_limit
$       then
$           lv_s_result = f$extract(0, lv_s_limit, lv_s_subject) + lv_s_end
$       endif
$       return
$!
$CONTAINS:
$       lv_s_result = "FALSE"
$       if p4 .nes. "" .and. -
           f$locate(p4, lv_s_subject) .lt. f$length(lv_s_subject)
$       then
$           lv_s_result = "TRUE"
$       endif
$       return
$!
$STARTS_WITH:
$       lv_s_result = "FALSE"
$       if f$extract(0, f$length(p4), lv_s_subject) .eqs. p4
$       then
$           lv_s_result = "TRUE"
$       endif
$       return
$!
$ENDS_WITH:
$       lv_s_result = "FALSE"
$       lv_s_start = f$length(lv_s_subject) - f$length(p4)
$       if lv_s_start .ge. 0
$       then
$           if f$extract(lv_s_start, f$length(p4), lv_s_subject) .eqs. p4
$           then
$               lv_s_result = "TRUE"
$           endif
$       endif
$       return
$!
$RANDOM:
$       lv_s_limit = f$integer(p3)
$       if lv_s_limit .le. 0
$       then
$           lv_s_limit = 32
$       endif
$!
$!      DCL has no random-number lexical.  Stir a 16-bit linear
$!      congruential generator with the fast-moving digits of F$UNIQUE,
$!      the clock and the CPU time; take four hex digits per round.  Good
$!      enough for keys in a toy framework, not for cryptography.
$!
$       lv_s_seed = f$integer(f$cvtime(, , "HUNDREDTH")) * 257 + -
                    f$getjpi("", "CPUTIM") + f$getjpi("", "BUFIO")
$       lv_s_result = ""
$random_loop:
$       if f$length(lv_s_result) .ge. lv_s_limit
$       then
$           lv_s_result = f$extract(0, lv_s_limit, lv_s_result)
$           return
$       endif
$       lv_s_unique = f$unique()
$       lv_s_stir = f$integer("%X" + f$extract(f$length(lv_s_unique) - 4, 4, -
                    lv_s_unique))
$       lv_s_seed = ((lv_s_seed + lv_s_stir) * 25173 + 13849) .and. %XFFFF
$       lv_s_result = lv_s_result + f$fao("!4XW", lv_s_seed)
$       goto random_loop
$!
$DCL_QUOTE:
$!
$!      Double each quotation mark, and split apostrophes out into their
$!      own literal so that no "''" can trigger symbol substitution when the
$!      generated procedure runs.
$!
$       lv_s_text = lv_s_subject
$       lv_s_search = """"
$       lv_s_with = """"""
$       gosub replace_all
$       lv_s_search = "'"
$       lv_s_with = """ + ""'"" + """
$       gosub replace_all
$       lv_s_result = """" + lv_s_text + """"
$       return
$!
$!+
$! Description:   String helpers used by views, responses and applications.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
