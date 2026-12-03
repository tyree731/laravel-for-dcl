$!
$! CONFIG/DATABASE.COM - Where models keep their data.
$!
$! The RMS driver stores each table as a record file named after the table
$! in the data directory, one record per row (see MODEL.COM).
$!
$       config set database.default /env=DB_CONNECTION "rms"
$       config set database.path    /env=DB_PATH "LARAVEL$APP:[DATABASE.DATA]"
$       exit 1
$!
$!+
$! Description:   Database (RMS record file) configuration.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
