$!
$! ROUTES/CONSOLE.COM - Closure-based Artisan commands.
$!
$       console command hello "write sys$output ""Hello from routes/console.com!""" -
            /purpose="Say hello"
$!
$       exit 1
$!
$!+
$! Description:   Closure-based console commands.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
