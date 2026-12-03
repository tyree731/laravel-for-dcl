$!
$! Migrator.com - Run, roll back and report database migrations.
$!
$! Usage:  @LARAVEL$ILLUMINATE:MIGRATOR MIGRATE|ROLLBACK|FRESH|STATUS [/QUIET]
$!
$! Migrations are the procedures in LARAVEL$APP:[DATABASE.MIGRATIONS],
$! run in name order (their names begin with a timestamp).  Each is called
$! with P1 = UP to apply it, or DOWN to undo it.  The ones applied are
$! recorded, with their batch number, in the MIGRATIONS.DAT table of the
$! database directory (config database.path).
$!
$!      MIGRATE     apply every pending migration as a new batch
$!      ROLLBACK    undo the most recent batch
$!      FRESH       drop every table, then MIGRATE
$!      STATUS      list the migrations and whether they have run
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       lv_mg_action = f$edit(p1, "UPCASE,TRIM")
$       lv_mg_quiet = f$edit(p2, "UPCASE") .eqs. "/QUIET"
$       lv_mg_actions = "/MIGRATE/ROLLBACK/FRESH/STATUS/"
$       if lv_mg_action .eqs. "" .or. -
           f$locate("/" + lv_mg_action + "/", lv_mg_actions) .ge. -
           f$length(lv_mg_actions)
$       then
$           write sys$error "%LARAVEL-E-BADACTION, unknown MIGRATOR action: ", p1
$           status = %X10000002
$           goto exit
$       endif
$       config get lv_mg_path database.path "LARAVEL$APP:[DATABASE.DATA]"
$       lv_mg_table = lv_mg_path + "MIGRATIONS.DAT"
$       gosub read_history
$       gosub 'lv_mg_action'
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
$! Load the history: lv_mg_ran = "|name|name|...", lv_mg_batch = highest
$! batch, lv_mg_history = records (name LV_US batch) separated by LV_RS.
$!
$read_history:
$       lv_mg_ran = "|"
$       lv_mg_batch = 0
$       lv_mg_history = ""
$       file exists lv_mg_found 'lv_mg_table'
$       if lv_mg_found .eqs. ""
$       then
$           return
$       endif
$       open/read lv_mg_in 'lv_mg_table'
$history_loop:
$       read/end_of_file=end_history_loop lv_mg_in lv_mg_record
$       lv_mg_name = f$element(0, lv_us, lv_mg_record)
$       lv_mg_number = f$integer(f$element(1, lv_us, lv_mg_record))
$       lv_mg_ran = lv_mg_ran + lv_mg_name + "|"
$       if lv_mg_number .gt. lv_mg_batch
$       then
$           lv_mg_batch = lv_mg_number
$       endif
$       if lv_mg_history .nes. ""
$       then
$           lv_mg_history = lv_mg_history + lv_rs
$       endif
$       lv_mg_history = lv_mg_history + lv_mg_record
$       goto history_loop
$end_history_loop:
$       close lv_mg_in
$       return
$!
$! Rewrite the history file from lv_mg_history.
$!
$write_history:
$       file delete 'lv_mg_table'
$       open/write lv_mg_out 'lv_mg_table'
$       lv_mg_i = 0
$write_loop:
$       lv_mg_record = f$element(lv_mg_i, lv_rs, lv_mg_history)
$       lv_mg_i = lv_mg_i + 1
$       if lv_mg_record .eqs. lv_rs .or. lv_mg_history .eqs. ""
$       then
$           goto end_write_loop
$       endif
$       write lv_mg_out lv_mg_record
$       goto write_loop
$end_write_loop:
$       close lv_mg_out
$       return
$!
$! The migration files, in name order, as "spec,spec,...".
$!
$list_files:
$       lv_mg_files = ""
$files_loop:
$       lv_mg_file = f$search("LARAVEL$APP:[DATABASE.MIGRATIONS]*.COM", 3)
$       if lv_mg_file .eqs. ""
$       then
$           return
$       endif
$       lv_mg_files = lv_mg_files + lv_mg_file + ","
$       goto files_loop
$!
$! Run migration lv_mg_file in direction lv_mg_direction; report it.
$!
$run_one:
$       lv_mg_name = f$edit(f$parse(lv_mg_file, , , "NAME"), "LOWERCASE")
$       lv_mg_start = f$cvtime(, "COMPARISON")
$       set noon
$       @'lv_mg_file' 'lv_mg_direction'
$       lv_mg_status = $status
$       set on
$       lv_mg_ms = f$integer(f$extract(20, 2, f$cvtime(, "COMPARISON"))) - -
                   f$integer(f$extract(20, 2, lv_mg_start))
$       if lv_mg_ms .lt. 0
$       then
$           lv_mg_ms = lv_mg_ms + 100
$       endif
$       lv_mg_result = f$string(lv_mg_ms * 10) + "ms DONE"
$       if .not. lv_mg_status
$       then
$           lv_mg_result = "FAIL"
$       endif
$       if .not. lv_mg_quiet
$       then
$           component task "''lv_mg_name'" "''lv_mg_result'"
$       endif
$       return
$!
$! -------------------------------------------------------------------------
$! Actions.
$! -------------------------------------------------------------------------
$MIGRATE:
$       gosub list_files
$       lv_mg_batch = lv_mg_batch + 1
$       lv_mg_count = 0
$       lv_mg_i = 0
$migrate_loop:
$       lv_mg_file = f$element(lv_mg_i, ",", lv_mg_files)
$       lv_mg_i = lv_mg_i + 1
$       if lv_mg_file .eqs. "," .or. lv_mg_file .eqs. ""
$       then
$           goto end_migrate_loop
$       endif
$       lv_mg_name = f$edit(f$parse(lv_mg_file, , , "NAME"), "LOWERCASE")
$       if f$locate("|" + lv_mg_name + "|", lv_mg_ran) .lt. f$length(lv_mg_ran)
$       then
$           goto migrate_loop
$       endif
$       if lv_mg_count .eq. 0 .and. .not. lv_mg_quiet
$       then
$           component info "Running migrations."
$       endif
$       lv_mg_direction = "UP"
$       gosub run_one
$       if .not. lv_mg_status
$       then
$           status = lv_mg_status
$           goto end_migrate_loop
$       endif
$       lv_mg_count = lv_mg_count + 1
$       if lv_mg_history .nes. ""
$       then
$           lv_mg_history = lv_mg_history + lv_rs
$       endif
$       lv_mg_history = lv_mg_history + lv_mg_name + lv_us + -
                        f$string(lv_mg_batch)
$       goto migrate_loop
$end_migrate_loop:
$       if lv_mg_count .gt. 0
$       then
$           gosub write_history
$           if .not. lv_mg_quiet
$           then
$               write sys$output ""
$           endif
$       else
$           if .not. lv_mg_quiet
$           then
$               component info "Nothing to migrate."
$           endif
$       endif
$       return
$!
$ROLLBACK:
$       if lv_mg_batch .eq. 0
$       then
$           component info "Nothing to rollback."
$           return
$       endif
$       component info "Rolling back migrations."
$!
$!      Undo the last batch, newest first.
$!
$       lv_mg_keep = ""
$       lv_mg_undo = ""
$       lv_mg_i = 0
$split_loop:
$       lv_mg_record = f$element(lv_mg_i, lv_rs, lv_mg_history)
$       lv_mg_i = lv_mg_i + 1
$       if lv_mg_record .eqs. lv_rs
$       then
$           goto end_split_loop
$       endif
$       if f$integer(f$element(1, lv_us, lv_mg_record)) .eq. lv_mg_batch
$       then
$           lv_mg_undo = f$element(0, lv_us, lv_mg_record) + "," + lv_mg_undo
$       else
$           if lv_mg_keep .nes. ""
$           then
$               lv_mg_keep = lv_mg_keep + lv_rs
$           endif
$           lv_mg_keep = lv_mg_keep + lv_mg_record
$       endif
$       goto split_loop
$end_split_loop:
$       lv_mg_i = 0
$undo_loop:
$       lv_mg_name = f$element(lv_mg_i, ",", lv_mg_undo)
$       lv_mg_i = lv_mg_i + 1
$       if lv_mg_name .eqs. "," .or. lv_mg_name .eqs. ""
$       then
$           goto end_undo_loop
$       endif
$       lv_mg_file = "LARAVEL$APP:[DATABASE.MIGRATIONS]" + lv_mg_name + ".COM"
$       lv_mg_direction = "DOWN"
$       gosub run_one
$       goto undo_loop
$end_undo_loop:
$       lv_mg_history = lv_mg_keep
$       gosub write_history
$       write sys$output ""
$       return
$!
$FRESH:
$       if .not. lv_mg_quiet
$       then
$           component info "Dropping all tables."
$       endif
$drop_loop:
$       lv_mg_file = f$search(lv_mg_path + "*.DAT;*", 4)
$       if lv_mg_file .eqs. ""
$       then
$           goto end_drop_loop
$       endif
$       delete/nolog 'lv_mg_file'
$       goto drop_loop
$end_drop_loop:
$       lv_mg_file = f$search(lv_mg_path + "*.SCHEMA;*", 5)
$       if lv_mg_file .nes. ""
$       then
$           delete/nolog 'lv_mg_file'
$           goto end_drop_loop
$       endif
$       lv_mg_ran = "|"
$       lv_mg_batch = 0
$       lv_mg_history = ""
$       gosub migrate
$       return
$!
$STATUS:
$       gosub list_files
$       write sys$output ""
$       component two_column "Migration name" "Batch / Status"
$       lv_mg_i = 0
$status_loop:
$       lv_mg_file = f$element(lv_mg_i, ",", lv_mg_files)
$       lv_mg_i = lv_mg_i + 1
$       if lv_mg_file .eqs. "," .or. lv_mg_file .eqs. ""
$       then
$           goto end_status_loop
$       endif
$       lv_mg_name = f$edit(f$parse(lv_mg_file, , , "NAME"), "LOWERCASE")
$       lv_mg_state = "Pending"
$       lv_mg_at = f$locate(lv_mg_name + lv_us, lv_mg_history)
$       if lv_mg_at .lt. f$length(lv_mg_history)
$       then
$           lv_mg_state = "[" + f$element(0, lv_rs, f$element(1, lv_us, -
                          f$extract(lv_mg_at, 999, lv_mg_history))) + "] Ran"
$       endif
$       component two_column "''lv_mg_name'" "''lv_mg_state'"
$       goto status_loop
$end_status_loop:
$       write sys$output ""
$       return
$!
$!+
$! Description:   Applies and rolls back database migrations.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
