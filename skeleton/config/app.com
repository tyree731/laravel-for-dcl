$!
$! CONFIG/APP.COM - Application configuration.
$!
$! Each value may come from the environment (.ENV or a logical name) via
$! /ENV=NAME, falling back to the value given.
$!
$       config set app.name     /env=APP_NAME     "Laravel"
$       config set app.env      /env=APP_ENV      "production"
$       config set app.debug    /env=APP_DEBUG    "false"
$       config set app.url      /env=APP_URL      "http://localhost"
$       config set app.port     /env=APP_PORT     "8000"
$       config set app.timezone /env=APP_TIMEZONE "UTC"
$       config set app.locale   /env=APP_LOCALE   "en"
$       config set app.key      /env=APP_KEY      ""
$       exit 1
$!
$!+
$! Description:   Application name, environment, debug mode and URL.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
