$!
$! ROUTES/WEB.COM - Web routes.
$!
$! Route parameters become local symbols, so controllers and views can use
$! them by name.  An action is "Controller@method" or a DCL command line.
$!
$       route get "/" "WelcomeController@index" /name=home
$!
$       route get "/hello/{name?}" "view hello"
$       route name hello
$!
$       route get "/users" "UserController@index" /name=users.index
$       route post "/users" "UserController@store" /name=users.store
$       route get "/users/{id}" "UserController@show" /name=users.show
$       route delete "/users/{id}" "UserController@destroy" /name=users.destroy
$!
$       route view "/about" about
$       route redirect "/home" "/"
$!
$       route group /prefix=admin /middleware=auth /name=admin.
$           route get "/dashboard" "response make ""Welcome, administrator."""
$           route name dashboard
$       route end
$!
$       exit 1
$!
$!+
$! Description:   Web routes.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
