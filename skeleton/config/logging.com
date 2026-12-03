$!
$! CONFIG/LOGGING.COM - Log channel and minimum level.
$!
$! Channels: SINGLE (STORAGE/LOGS/LARAVEL.LOG), DAILY (one file per day),
$! STDERR (SYS$ERROR, which a TCP/IP service writes to its run log), NULL.
$!
$       config set logging.default /env=LOG_CHANNEL "single"
$       config set logging.level   /env=LOG_LEVEL   "debug"
$       exit 1
$!
$!+
$! Description:   Logging configuration.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
