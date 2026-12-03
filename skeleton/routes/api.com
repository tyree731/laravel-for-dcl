$!
$! ROUTES/API.COM - API routes, served under /api.
$!
$       route get "/users" "UserController@api_index" /name=api.users
$       route get "/status" "response json framework=lv_framework_name version=lv_version"
$!
$       exit 1
$!
$!+
$! Description:   API routes.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
