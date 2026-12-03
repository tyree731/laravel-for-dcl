$!
$! Schema.com - Create and drop tables (Laravel's Schema builder).
$!
$! Usage:  SCHEMA CREATE table column ... [/TIMESTAMPS]
$!         SCHEMA DROP table
$!         SCHEMA HAS out table           "TRUE" or "FALSE"
$!         SCHEMA COLUMNS out table       comma list of the columns
$!
$!      $       schema create users name email /timestamps
$!
$! A table is an RMS indexed file, TABLE.DAT, in the directory named by
$! config database.path.  Every table starts with the column ID, an
$! auto-incrementing primary key (Laravel's $table->id()): the first ten
$! characters of each record are the zero-padded id, the primary key of
$! the file.  The other columns follow, separated by LV_US (ASCII 31).
$! /TIMESTAMPS adds CREATED_AT and UPDATED_AT, filled in by MODEL.COM.
$! The column list is kept in TABLE.SCHEMA beside the data file.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       lv_argv = p1 + lv_us + p2 + lv_us + p3 + lv_us + p4 + lv_us + -
                  p5 + lv_us + p6 + lv_us + p7 + lv_us + p8
$       lv_argn = 2
$       lv_argq = ""
$       @laravel$illuminate:args
$       lv_sc_action = f$edit(lv_arg_1, "UPCASE")
$       lv_sc_actions = "/CREATE/DROP/HAS/COLUMNS/"
$       if lv_sc_action .eqs. "" .or. -
           f$locate("/" + lv_sc_action + "/", lv_sc_actions) .ge. -
           f$length(lv_sc_actions)
$       then
$           write sys$error "%LARAVEL-E-BADACTION, unknown SCHEMA action: ", p1
$           status = %X10000002
$           goto exit
$       endif
$       config get lv_sc_path database.path "LARAVEL$APP:[DATABASE.DATA]"
$       gosub 'lv_sc_action'
$       goto exit
$fail:
$       status = $status
$exit:
$       @laravel$illuminate:args restore
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: file names for table lv_sc_table.
$! -------------------------------------------------------------------------
$table_files:
$       lv_sc_table = f$edit(lv_sc_table, "UPCASE,COLLAPSE")
$       lv_sc_data = lv_sc_path + lv_sc_table + ".DAT"
$       lv_sc_schema = lv_sc_path + lv_sc_table + ".SCHEMA"
$       return
$!
$CREATE:
$       lv_sc_table = lv_arg_2
$       gosub table_files
$       file exists lv_sc_found 'lv_sc_data'
$       if lv_sc_found .nes. ""
$       then
$           write sys$error "%LARAVEL-E-EXISTS, table already exists: ", -
                f$edit(lv_sc_table, "LOWERCASE")
$           status = %X10000002
$           return
$       endif
$       lv_sc_columns = "id"
$       lv_sc_i = 2
$column_loop:
$       lv_sc_i = lv_sc_i + 1
$       if lv_sc_i .gt. lv_argc
$       then
$           goto end_column_loop
$       endif
$       lv_sc_columns = lv_sc_columns + "," + -
                        f$edit(lv_arg_'lv_sc_i', "LOWERCASE,COLLAPSE")
$       goto column_loop
$end_column_loop:
$       if f$type(lv_q_timestamps) .nes. ""
$       then
$           lv_sc_columns = lv_sc_columns + ",created_at,updated_at"
$       endif
$!
$!      The data file: indexed, primary key = the ten-digit id.
$!
$       lv_sc_fdl = "LARAVEL$APP:[STORAGE.FRAMEWORK.CACHE]TABLE_" + -
                    f$unique() + ".FDL"
$       open/write lv_sc_out 'lv_sc_fdl'
$       write lv_sc_out "TITLE   ""Laravel for DCL table ", lv_sc_table, """"
$       write lv_sc_out "FILE"
$       write lv_sc_out "        ORGANIZATION            indexed"
$       write lv_sc_out "RECORD"
$       write lv_sc_out "        CARRIAGE_CONTROL        carriage_return"
$       write lv_sc_out "        FORMAT                  variable"
$       write lv_sc_out "KEY 0"
$       write lv_sc_out "        CHANGES                 no"
$       write lv_sc_out "        DUPLICATES              no"
$       write lv_sc_out "        SEG0_LENGTH             10"
$       write lv_sc_out "        SEG0_POSITION           0"
$       write lv_sc_out "        TYPE                    string"
$       close lv_sc_out
$       create/fdl='lv_sc_fdl' 'lv_sc_data'
$       delete/nolog 'lv_sc_fdl';*
$       open/write lv_sc_out 'lv_sc_schema'
$       write lv_sc_out lv_sc_columns
$       close lv_sc_out
$       return
$!
$DROP:
$       lv_sc_table = lv_arg_2
$       gosub table_files
$       file delete 'lv_sc_data'
$       file delete 'lv_sc_schema'
$       return
$!
$HAS:
$       lv_sc_out = lv_arg_2
$       lv_sc_table = lv_arg_3
$       gosub table_files
$       file exists lv_sc_found 'lv_sc_schema'
$       'lv_sc_out' == "FALSE"
$       if lv_sc_found .nes. ""
$       then
$           'lv_sc_out' == "TRUE"
$       endif
$       return
$!
$COLUMNS:
$       lv_sc_out = lv_arg_2
$       lv_sc_table = lv_arg_3
$       gosub table_files
$       'lv_sc_out' == ""
$       file exists lv_sc_found 'lv_sc_schema'
$       if lv_sc_found .eqs. ""
$       then
$           return
$       endif
$       open/read lv_sc_in 'lv_sc_schema'
$       read/end_of_file=columns_done lv_sc_in lv_sc_columns
$       'lv_sc_out' == lv_sc_columns
$columns_done:
$       close lv_sc_in
$       return
$!
$!+
$! Description:   Table creation for RMS indexed files (Schema builder).
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
