$!
$! RUN_TESTS.COM - Run the framework's own test suite.
$!
$! Usage:  @[.TESTS]RUN_TESTS [/FILTER=text] [/STOP_ON_FAILURE]
$!
$! The framework is tested the way an application is: through the sample
$! application in [.SKELETON], with ARTISAN TEST pointed at this directory
$! (/PATH).  Then the skeleton's own tests run too.  Works on OpenVMS and,
$! with the DCL interpreter, on Linux, macOS and Windows.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       here = f$environment("PROCEDURE")
$       tests_dir = f$parse(here, , , "DEVICE") + f$parse(here, , , "DIRECTORY")
$       skeleton_dir = tests_dir - ".TESTS]" + ".SKELETON]"
$       artisan = skeleton_dir + "ARTISAN.COM"
$!
$!      A fresh checkout has no .ENV (it is not kept in the repository), so
$!      make one from .ENV.EXAMPLE, as "cp .env.example .env" would.
$!
$       if f$search(skeleton_dir + ".ENV") .eqs. ""
$       then
$           gosub make_env
$       endif
$!
$!      A failing suite must not stop the next one from running.
$!
$       set noon
$       write sys$output ""
$       write sys$output "  Framework tests"
$       @'artisan' test "/PATH=''tests_dir'" 'p1' 'p2'
$       status = $status
$       write sys$output "  Application (skeleton) tests"
$       @'artisan' test 'p1' 'p2'
$       if .not. $status
$       then
$           status = $status
$       endif
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! Copy .ENV.EXAMPLE to .ENV line by line: COPY would fill the empty name
$! of ".ENV" from the input file's name.  On ODS-5 the first dot of
$! ".env.example" is escaped: ^.ENV.EXAMPLE.
$!
$make_env:
$       open/read env_in 'skeleton_dir'^.ENV.EXAMPLE
$       open/write env_out 'skeleton_dir'.ENV
$env_loop:
$       read/end_of_file=end_env_loop env_in env_line
$       write env_out env_line
$       goto env_loop
$end_env_loop:
$       close env_out
$       close env_in
$       return
$!
$!+
$! Description:   Runs the framework and skeleton test suites.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
