$!
$! MAKE_MIGRATION.COM - ARTISAN MAKE:MIGRATION
$!
$! Usage:  ARTISAN MAKE:MIGRATION name
$!
$! Creates the migration from the stub LARAVEL$FRAMEWORK:[STUBS]MIGRATION.STUB.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       if lv_arg_2 .eqs. ""
$       then
$           component error "Not enough arguments (missing: ""name"")."
$           status = %X10000002
$           goto exit
$       endif
$       lv_gen_input = lv_arg_2
$       str snake lv_gen_name lv_gen_input
$       lv_gen_class = lv_gen_name
$!
$!      "create_flights_table" -> table "flights".
$!
$       lv_gen_table = lv_gen_name - "create_" - "_table"
$       stamp = f$cvtime(, "COMPARISON")
$       stamp = f$extract(0, 4, stamp) + "_" + f$extract(5, 2, stamp) + "_" + -
                f$extract(8, 2, stamp) + "_" + f$extract(11, 2, stamp) + -
                f$extract(14, 2, stamp) + f$extract(17, 2, stamp)
$       lv_gen_path = "database/migrations/" + stamp + "_" + lv_gen_name + ".com"
$       target = "LARAVEL$APP:[DATABASE.MIGRATIONS]" + stamp + "_" + lv_gen_name + ".COM"
$       @laravel$illuminate:generator migration "''target'" "Migration"
$       status = $status
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Create a new migration file
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
