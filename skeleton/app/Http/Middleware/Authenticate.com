$!
$! APP/HTTP/MIDDLEWARE/AUTHENTICATE.COM - The "auth" middleware.
$!
$! Middleware runs with P1 = HANDLE before the route's action and P1 =
$! AFTER once it has produced a response.  Answering (ABORT, REDIRECT, a
$! RESPONSE) during HANDLE stops the request there.
$!
$! This one admits a request that presents the application key as a
$! bearer token ("Authorization: Bearer <APP_KEY>") or as ?token=<APP_KEY>.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       if p1 .nes. "HANDLE"
$       then
$           goto exit
$       endif
$       config get app_key app.key ""
$       request header authorization "Authorization" ""
$       request input token "token" ""
$       if app_key .eqs. "" .or. (authorization .nes. "Bearer " + app_key -
           .and. token .nes. app_key)
$       then
$           abort 401
$           status = $status
$       endif
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Requires the application key as a bearer token.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
