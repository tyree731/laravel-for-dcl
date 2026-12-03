$!
$! Model.com - Eloquent-style models stored in RMS indexed files.
$!
$! Usage (the "model" helper; results are GLOBAL symbols named by "out"):
$!
$!      MODEL ALL out Model                     every row, a collection
$!      MODEL WHERE out Model column value      rows whose column = value
$!      MODEL FIND out Model id                 one row
$!      MODEL FIND_OR_FAIL out Model id         one row, or ABORT 404
$!      MODEL CREATE out Model column[=symbol] ...
$!      MODEL UPDATE Model id column[=symbol] ...
$!      MODEL DELETE Model id
$!      MODEL COUNT out Model
$!      MODEL DEFINE Model [/TABLE=t] [/FILLABLE=(c,...)]   (APP/MODELS)
$!
$!      $       name = "Ada Lovelace"
$!      $       email = "ada@example.com"
$!      $       model create user User name email
$!      $       write sys$output "Created user ", user_id
$!      $       model find_or_fail user User 'id'
$!      $       model all users User
$!
$! FIND and CREATE set "out" to the id ("" when not found) and out_column
$! for every column: user_id, user_name, user_email.
$!
$! ALL and WHERE return a collection: "out" holds the rows separated by
$! LV_RS, each row's columns separated by LV_US; out_FIELDS lists the
$! columns and out_COUNT the rows.  Blade's @foreach and RESPONSE JSON
$! /COLLECTION understand collections.
$!
$! CREATE and UPDATE take column values from symbols, by name, like
$! RESPONSE JSON: "email" uses the symbol EMAIL, "email=address" the symbol
$! ADDRESS.  Only columns listed in the model's /FILLABLE may be assigned
$! (Laravel's mass-assignment protection), and CREATED_AT and UPDATED_AT
$! are maintained automatically.
$!
$! Models map to tables by Laravel's convention (User -> users, Category ->
$! categories) unless APP/MODELS/<MODEL>.COM says otherwise with DEFINE.
$! "table:name" in place of a model names a table directly.
$!
$! Locals use the LV_MD_ prefix so they never hide the caller's symbols.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       lv_argv = p1 + lv_us + p2 + lv_us + p3 + lv_us + p4 + lv_us + -
                  p5 + lv_us + p6 + lv_us + p7 + lv_us + p8
$       lv_argn = 8
$       lv_argq = ""
$       if f$edit(p1, "UPCASE") .eqs. "DEFINE"
$       then
$           lv_argn = 2
$       endif
$       @laravel$illuminate:args
$       lv_md_action = f$edit(lv_arg_1, "UPCASE")
$       lv_md_actions = "/ALL/WHERE/FIND/FIND_OR_FAIL/CREATE/UPDATE/DELETE/" + -
                        "COUNT/DEFINE/"
$       if lv_md_action .eqs. "" .or. -
           f$locate("/" + lv_md_action + "/", lv_md_actions) .ge. -
           f$length(lv_md_actions)
$       then
$           write sys$error "%LARAVEL-E-BADACTION, unknown MODEL action: ", p1
$           status = %X10000002
$           goto exit
$       endif
$!
$! Copy the arguments: other helpers overwrite LV_ARG_n.
$!
$       lv_md_argc = lv_argc
$       lv_md_i = 0
$copy_loop:
$       lv_md_i = lv_md_i + 1
$       if lv_md_i .gt. lv_md_argc
$       then
$           goto end_copy_loop
$       endif
$       lv_md_arg_'lv_md_i' = lv_arg_'lv_md_i'
$       goto copy_loop
$end_copy_loop:
$       if lv_md_action .eqs. "DEFINE"
$       then
$           gosub define
$           goto exit
$       endif
$       lv_md_out = lv_md_arg_2
$       lv_md_model = lv_md_arg_3
$       if lv_md_action .eqs. "UPDATE" .or. lv_md_action .eqs. "DELETE"
$       then
$           lv_md_out = ""
$           lv_md_model = lv_md_arg_2
$       endif
$       gosub resolve_table
$       if .not. status
$       then
$           goto exit
$       endif
$       gosub 'lv_md_action'
$       goto exit
$fail:
$       status = $status
$       if f$trnlnm("LV_MD_DB") .nes. ""
$       then
$           close lv_md_db
$       endif
$exit:
$       @laravel$illuminate:args restore
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutines.
$! -------------------------------------------------------------------------
$!
$! Find the table, data file and columns for lv_md_model.
$!
$resolve_table:
$!
$!      "table:users" names a table directly (used by VALIDATE's unique).
$!
$       if f$edit(f$extract(0, 6, lv_md_model), "LOWERCASE") .eqs. "table:"
$       then
$           lv_md_table = f$edit(f$extract(6, 99, lv_md_model), "LOWERCASE")
$           lv_md_key = "TABLE$" + f$edit(lv_md_table, "UPCASE")
$           lv_model_'lv_md_key'_table == lv_md_table
$       endif
$       lv_md_key = f$edit(lv_md_model, "UPCASE,COLLAPSE") - ":"
$       if f$extract(0, 5, lv_md_key) .eqs. "TABLE"
$       then
$           lv_md_key = "TABLE$" + f$extract(5, 99, lv_md_key)
$       endif
$       if f$type(lv_model_'lv_md_key'_table) .eqs. ""
$       then
$           file exists lv_md_found "LARAVEL$APP:[APP.MODELS]''lv_md_key'.COM"
$           if lv_md_found .nes. ""
$           then
$               @'lv_md_found'
$           endif
$       endif
$       if f$type(lv_model_'lv_md_key'_table) .eqs. ""
$       then
$           str snake lv_md_snake lv_md_model
$           lv_md_table = lv_md_snake
$           lv_md_last = f$extract(f$length(lv_md_table), 1, " " + lv_md_table)
$           if lv_md_last .eqs. "y"
$           then
$               lv_md_table = f$extract(0, f$length(lv_md_table) - 1, -
                                        lv_md_table) + "ies"
$           else
$               if lv_md_last .eqs. "s" .or. lv_md_last .eqs. "x"
$               then
$                   lv_md_table = lv_md_table + "es"
$               else
$                   lv_md_table = lv_md_table + "s"
$               endif
$           endif
$           lv_model_'lv_md_key'_table == lv_md_table
$       endif
$       lv_md_table = lv_model_'lv_md_key'_table
$       lv_md_fillable = "*"
$       if f$type(lv_model_'lv_md_key'_fillable) .nes. ""
$       then
$           lv_md_fillable = lv_model_'lv_md_key'_fillable
$       endif
$       config get lv_md_path database.path "LARAVEL$APP:[DATABASE.DATA]"
$       lv_md_data = lv_md_path + lv_md_table + ".DAT"
$       schema columns lv_md_columns 'lv_md_table'
$       if lv_md_columns .eqs. ""
$       then
$           write sys$error "%LARAVEL-E-NOTABLE, table ", lv_md_table, -
                " does not exist; run ARTISAN MIGRATE"
$           status = %X10000002
$       endif
$       return
$!
$! Zero-pad lv_md_id into the ten-character key lv_md_record_key.
$!
$make_key:
$       lv_md_record_key = f$fao("!10ZL", f$integer(lv_md_id))
$       return
$!
$! Split record lv_md_record into out_<column> symbols; out = id.
$!
$hydrate:
$       lv_md_c = 0
$hydrate_loop:
$       lv_md_column = f$element(lv_md_c, ",", lv_md_columns)
$       if lv_md_column .eqs. ","
$       then
$           goto end_hydrate_loop
$       endif
$       lv_md_value = f$element(lv_md_c, lv_us, lv_md_record)
$       if lv_md_value .eqs. lv_us
$       then
$           lv_md_value = ""
$       endif
$       if lv_md_c .eq. 0
$       then
$           lv_md_value = f$string(f$integer(lv_md_value))
$       endif
$       'lv_md_out'_'lv_md_column' == lv_md_value
$       lv_md_c = lv_md_c + 1
$       goto hydrate_loop
$end_hydrate_loop:
$       'lv_md_out' == 'lv_md_out'_id
$       return
$!
$! Clear out and out_<column> (not found).
$!
$clear_row:
$       lv_md_c = 0
$clear_loop:
$       lv_md_column = f$element(lv_md_c, ",", lv_md_columns)
$       if lv_md_column .eqs. ","
$       then
$           'lv_md_out' == ""
$           return
$       endif
$       'lv_md_out'_'lv_md_column' == ""
$       lv_md_c = lv_md_c + 1
$       goto clear_loop
$!
$! A record's id as it appears in a collection (no leading zeros).
$!
$display_record:
$       lv_md_rest = f$extract(10, f$length(lv_md_record), lv_md_record)
$       lv_md_shown = f$string(f$integer(f$extract(0, 10, lv_md_record))) + -
                      lv_md_rest
$       return
$!
$! Build a record from the column=symbol arguments (from argument 4 for
$! CREATE, 4 for UPDATE), over the existing values in lv_md_record.
$!
$assign_columns:
$       lv_md_now = f$extract(0, 19, f$cvtime(, "COMPARISON"))
$       lv_md_new = ""
$       lv_md_c = 0
$assign_loop:
$       lv_md_column = f$element(lv_md_c, ",", lv_md_columns)
$       if lv_md_column .eqs. ","
$       then
$           goto end_assign_loop
$       endif
$       lv_md_value = f$element(lv_md_c, lv_us, lv_md_record)
$       if lv_md_value .eqs. lv_us
$       then
$           lv_md_value = ""
$       endif
$       if lv_md_column .eqs. "updated_at" .or. (lv_md_column .eqs. -
           "created_at" .and. lv_md_action .eqs. "CREATE")
$       then
$           lv_md_value = lv_md_now
$       endif
$!
$!      Is this column among the arguments?
$!
$       lv_md_a = lv_md_first_pair - 1
$pair_loop:
$       lv_md_a = lv_md_a + 1
$       if lv_md_a .gt. lv_md_argc .or. lv_md_c .eq. 0
$       then
$           goto end_pair_loop
$       endif
$       lv_md_pair = lv_md_arg_'lv_md_a'
$       lv_md_name = f$edit(f$element(0, "=", lv_md_pair), "LOWERCASE")
$       if lv_md_name .nes. lv_md_column
$       then
$           goto pair_loop
$       endif
$       if lv_md_fillable .nes. "*" .and. -
           f$locate("," + lv_md_name + ",", "," + lv_md_fillable + ",") .ge. -
           f$length(lv_md_fillable) + 2
$       then
$           write sys$error "%LARAVEL-W-GUARDED, ", lv_md_name, -
                " is not fillable on ", lv_md_model
$           goto pair_loop
$       endif
$       lv_md_symbol = f$element(1, "=", lv_md_pair)
$       if lv_md_symbol .eqs. "="
$       then
$           lv_md_symbol = lv_md_name
$       endif
$       lv_md_value = ""
$       if f$type('lv_md_symbol') .nes. ""
$       then
$           lv_md_value = f$string('lv_md_symbol')
$       endif
$!
$!      Separators and line breaks cannot be stored inside a column.
$!
$       lv_md_value = lv_md_value - lv_us - lv_rs - lv_lf
$end_pair_loop:
$       if lv_md_c .gt. 0
$       then
$           lv_md_new = lv_md_new + lv_us
$       endif
$       if lv_md_c .eq. 0
$       then
$           lv_md_value = lv_md_record_key
$       endif
$       lv_md_new = lv_md_new + lv_md_value
$       lv_md_c = lv_md_c + 1
$       goto assign_loop
$end_assign_loop:
$       return
$!
$! Read the whole table into a collection, keeping rows for which
$! lv_md_filter_column (if any) equals lv_md_filter_value.
$!
$collect:
$       lv_md_rows = ""
$       lv_md_count = 0
$       lv_md_filter_index = -1
$       lv_md_c = 0
$find_column_loop:
$       lv_md_column = f$element(lv_md_c, ",", lv_md_columns)
$       if lv_md_filter_column .eqs. "" .or. lv_md_column .eqs. ","
$       then
$           goto end_find_column_loop
$       endif
$       if lv_md_column .eqs. lv_md_filter_column
$       then
$           lv_md_filter_index = lv_md_c
$       endif
$       lv_md_c = lv_md_c + 1
$       goto find_column_loop
$end_find_column_loop:
$       open/read lv_md_db 'lv_md_data'
$collect_loop:
$       read/end_of_file=end_collect_loop lv_md_db lv_md_record
$       if lv_md_filter_index .ge. 0
$       then
$           lv_md_value = f$element(lv_md_filter_index, lv_us, lv_md_record)
$           if lv_md_filter_index .eq. 0
$           then
$               lv_md_value = f$string(f$integer(lv_md_value))
$           endif
$           if lv_md_value .nes. lv_md_filter_value
$           then
$               goto collect_loop
$           endif
$       endif
$       gosub display_record
$       if lv_md_count .gt. 0
$       then
$           lv_md_rows = lv_md_rows + lv_rs
$       endif
$       lv_md_rows = lv_md_rows + lv_md_shown
$       lv_md_count = lv_md_count + 1
$       goto collect_loop
$end_collect_loop:
$       close lv_md_db
$       'lv_md_out' == lv_md_rows
$       'lv_md_out'_fields == lv_md_columns
$       'lv_md_out'_count == lv_md_count
$       return
$!
$! -------------------------------------------------------------------------
$! Actions.
$! -------------------------------------------------------------------------
$DEFINE:
$       lv_md_key = f$edit(lv_md_arg_2, "UPCASE,COLLAPSE")
$       if f$type(lv_q_table) .nes. ""
$       then
$           lv_model_'lv_md_key'_table == f$edit(lv_q_table, "LOWERCASE")
$       endif
$       if f$type(lv_q_fillable) .nes. ""
$       then
$           lv_model_'lv_md_key'_fillable == f$edit(lv_q_fillable, "LOWERCASE")
$       endif
$       return
$!
$ALL:
$       lv_md_filter_column = ""
$       gosub collect
$       return
$!
$WHERE:
$       lv_md_filter_column = f$edit(lv_md_arg_4, "LOWERCASE,COLLAPSE")
$       lv_md_filter_value = lv_md_arg_5
$       gosub collect
$       return
$!
$COUNT:
$       lv_md_filter_column = ""
$       lv_md_target = lv_md_out
$       lv_md_out = "lv_model_scratch"
$       gosub collect
$       'lv_md_target' == lv_md_count
$       return
$!
$FIND:
$FIND_OR_FAIL:
$       lv_md_id = lv_md_arg_4
$       gosub make_key
$       open/read lv_md_db 'lv_md_data'
$       read/key="''lv_md_record_key'"/error=not_found lv_md_db lv_md_record
$       close lv_md_db
$       gosub hydrate
$       return
$not_found:
$       close lv_md_db
$       gosub clear_row
$       if lv_md_action .eqs. "FIND_OR_FAIL"
$       then
$           abort 404
$           status = $status
$       endif
$       return
$!
$CREATE:
$!
$!      The next id: one more than the highest key (the last record).
$!
$       lv_md_id = 0
$       open/read lv_md_db 'lv_md_data'
$last_loop:
$       read/end_of_file=end_last_loop lv_md_db lv_md_record
$       if f$integer(f$extract(0, 10, lv_md_record)) .gt. lv_md_id
$       then
$           lv_md_id = f$integer(f$extract(0, 10, lv_md_record))
$       endif
$       goto last_loop
$end_last_loop:
$       close lv_md_db
$       lv_md_id = lv_md_id + 1
$       gosub make_key
$       lv_md_record = ""
$       lv_md_first_pair = 4
$       gosub assign_columns
$       open/read/write lv_md_db 'lv_md_data'
$       write lv_md_db lv_md_new
$       close lv_md_db
$       lv_md_record = lv_md_new
$       gosub hydrate
$       return
$!
$UPDATE:
$       lv_md_id = lv_md_arg_3
$       gosub make_key
$       open/read/write lv_md_db 'lv_md_data'
$       read/key="''lv_md_record_key'"/error=update_failed lv_md_db lv_md_record
$       lv_md_first_pair = 4
$       gosub assign_columns
$       write/update lv_md_db lv_md_new
$       close lv_md_db
$       return
$update_failed:
$       close lv_md_db
$       status = $status
$       return
$!
$DELETE:
$       lv_md_id = lv_md_arg_3
$       gosub make_key
$       open/read/write lv_md_db 'lv_md_data'
$       read/delete/key="''lv_md_record_key'"/error=delete_failed -
            lv_md_db lv_md_record
$delete_failed:
$       close lv_md_db
$       return
$!
$!+
$! Description:   Models over RMS indexed files (Eloquent).
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
