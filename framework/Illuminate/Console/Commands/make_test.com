$!
$! MAKE_TEST.COM - ARTISAN MAKE:TEST
$!
$! Usage:  ARTISAN MAKE:TEST name
$!
$! Creates the test from the stub LARAVEL$FRAMEWORK:[STUBS]TEST.STUB.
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
$!
$!      Laravel's names: make:test User gives tests/Feature/UserTest.com,
$!      /UNIT (or --unit) puts it in tests/Unit.
$!
$       str studly lv_gen_class lv_gen_input
$       if f$extract(f$length(lv_gen_class), 4, "    " + lv_gen_class) .nes. "Test"
$       then
$           lv_gen_class = lv_gen_class + "Test"
$       endif
$       str snake lv_gen_name lv_gen_class
$       directory = "Feature"
$       if f$type(lv_q_unit) .nes. ""
$       then
$           directory = "Unit"
$       endif
$       lv_gen_path = "tests/" + directory + "/" + lv_gen_class + ".com"
$       target = "LARAVEL$APP:[TESTS." + directory + "]" + lv_gen_class + ".COM"
$       @laravel$illuminate:generator test "''target'" "Test"
$       status = $status
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Create a new test class
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
