$!
$! MAKE_VIEW.COM - ARTISAN MAKE:VIEW
$!
$! Usage:  ARTISAN MAKE:VIEW name
$!
$! Creates the view from the stub LARAVEL$FRAMEWORK:[STUBS]VIEW.STUB.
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
$       lv_gen_name = f$edit(lv_gen_input, "LOWERCASE")
$       lv_gen_class = lv_gen_name
$       directory = "000000"
$       base = lv_gen_name
$       dot = f$locate(".", lv_gen_name)
$       if dot .lt. f$length(lv_gen_name)
$       then
$           directory = f$extract(0, dot, lv_gen_name)
$           base = f$extract(dot + 1, 999, lv_gen_name)
$           if f$parse("LARAVEL$APP:[RESOURCES.VIEWS.''directory']") .eqs. ""
$           then
$               create/directory LARAVEL$APP:[RESOURCES.VIEWS.'directory']
$           endif
$       endif
$       target = "LARAVEL$APP:[RESOURCES.VIEWS." + directory + "]" + base + ".BLADE"
$       if directory .eqs. "000000"
$       then
$           target = "LARAVEL$APP:[RESOURCES.VIEWS]" + base + ".BLADE"
$       endif
$       lv_gen_path = "resources/views/" + base + ".blade"
$       if directory .nes. "000000"
$       then
$           lv_gen_path = "resources/views/" + directory + "/" + base + ".blade"
$       endif
$       @laravel$illuminate:generator view "''target'" "View"
$       status = $status
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Create a new Blade view
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
