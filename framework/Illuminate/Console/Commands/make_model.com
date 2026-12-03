$!
$! MAKE_MODEL.COM - ARTISAN MAKE:MODEL
$!
$! Usage:  ARTISAN MAKE:MODEL name [/MIGRATION]
$!
$! Creates the model from the stub LARAVEL$FRAMEWORK:[STUBS]MODEL.STUB.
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
$       str studly lv_gen_class lv_gen_input
$       str snake lv_gen_name lv_gen_class
$       lv_gen_table = lv_gen_name + "s"
$       lv_gen_path = "app/Models/" + lv_gen_class + ".com"
$       target = "LARAVEL$APP:[APP.MODELS]" + lv_gen_class + ".COM"
$       @laravel$illuminate:generator model "''target'" "Model"
$       status = $status
$!
$!      /MIGRATION (or --migration): also make create_<table>_table.
$!
$       if .not. status .or. f$type(lv_q_migration) .eqs. ""
$       then
$           goto exit
$       endif
$       if lv_q_migration
$       then
$           lv_arg_2 == "create_" + lv_gen_table + "_table"
$           @laravel$framework:[illuminate.console.commands]make_migration
$           status = $status
$       endif
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Create a new model class
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
