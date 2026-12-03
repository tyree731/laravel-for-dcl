$!
$! BOOTSTRAP/APP.COM - Create the application.
$!
$! Called by ARTISAN.COM and PUBLIC/INDEX.COM.  Defines LARAVEL$APP (this
$! application's root, rooted and concealed), finds the framework, boots it
$! and configures routing and middleware.  The framework is found in:
$!
$!   1. LARAVEL$APP:[VENDOR.LARAVEL.FRAMEWORK]  (vendored, by LARAVEL NEW)
$!   2. the LARAVEL$FRAMEWORK logical name     (installed kit, see STARTUP)
$!   3. a FRAMEWORK directory beside the app   (the source repository)
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       here = f$environment("PROCEDURE")
$       app_dir = f$parse(here, , , "DEVICE") + f$parse(here, , , "DIRECTORY")
$       app_dir = app_dir - ".BOOTSTRAP]"
$       define/process/nolog/translation=concealed laravel$app 'app_dir'.]
$!
$! Find the framework root, as a rooted directory specification.
$!
$       framework = ""
$       vendored = app_dir + ".VENDOR.LARAVEL.FRAMEWORK."
$       vendored_com = vendored + "ILLUMINATE.FOUNDATION]APPLICATION.COM"
$       if f$search(vendored_com, 1) .nes. ""
$       then
$           framework = vendored + "]"
$           drained = f$search(vendored_com, 1)
$       endif
$       if framework .eqs. "" .and. f$trnlnm("LARAVEL$FRAMEWORK") .nes. ""
$       then
$           installed = f$trnlnm("LARAVEL$FRAMEWORK") - "]"
$           if f$extract(f$length(installed), 1, " " + installed) .nes. "."
$           then
$               installed = installed + "."
$           endif
$           framework = installed + "]"
$       endif
$       if framework .eqs. ""
$       then
$           gosub find_sibling
$       endif
$       application_com = framework - ".]" + -
                          ".ILLUMINATE.FOUNDATION]APPLICATION.COM"
$!
$!      F$SEARCH of the same name twice in one stream returns "" the second
$!      time, so each check uses its own stream and reads it to the end.
$!
$       found = f$search(application_com, 2)
$       drained = f$search(application_com, 2)
$       if found .eqs. ""
$       then
$           write sys$error "%LARAVEL-F-NOFRAMEWORK, ", -
                "Laravel for DCL framework not found"
$           status = %X10000004
$           goto exit
$       endif
$       @'application_com' configure 'framework'
$!
$! Configure the application.
$!
$       application with_routing /web=web /api=api /commands=console -
            /health="/up"
$       application with_middleware /alias=(auth=authenticate)
$!
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! FIND_SIBLING: the FRAMEWORK directory next to the application directory
$! (DKA0:[SRC.SKELETON] -> DKA0:[SRC.FRAMEWORK.]).
$! -------------------------------------------------------------------------
$find_sibling:
$       parent = f$extract(0, f$locate("[", app_dir) + 1, app_dir)
$       path = app_dir - parent
$       dot = f$length(path)
$find_dot_loop:
$       dot = dot - 1
$       if dot .lt. 0
$       then
$           goto end_find_dot_loop
$       endif
$       if f$extract(dot, 1, path) .nes. "."
$       then
$           goto find_dot_loop
$       endif
$       parent = parent + f$extract(0, dot, path) + "."
$end_find_dot_loop:
$       framework = parent + "FRAMEWORK.]"
$       return
$!
$!+
$! Description:   Application bootstrap: logical names, framework, routing.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
