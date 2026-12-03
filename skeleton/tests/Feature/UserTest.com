$!
$! TESTS/FEATURE/USER_TEST.COM - Users: an Eloquent-style model on RMS.
$!
$! ARTISAN TEST runs MIGRATE:FRESH on a scratch database before each test
$! file, so these tests start with an empty USERS table.
$!
$       call 'p1'
$       exit $status
$!
$test_the_user_list_starts_empty: subroutine
$       test get "/users"
$       assert ok
$       assert see "No users yet."
$       endsubroutine
$!
$test_a_user_can_be_created: subroutine
$       test post "/users" "name=Grace+Hopper&email=grace%40example.com"
$       assert redirect "/users/1"
$       test get "/users/1"
$       assert ok
$       assert see "Grace Hopper"
$       assert see "grace@example.com"
$       endsubroutine
$!
$test_the_list_shows_the_new_user: subroutine
$       test get "/users"
$       assert see "Grace Hopper"
$       assert see "1 user(s)"
$       endsubroutine
$!
$test_input_is_trimmed_by_middleware: subroutine
$       test post "/users" "name=++Alan+Turing++&email=alan%40example.com"
$       assert redirect "/users/2"
$       test get "/users/2"
$       assert see "<h1>Alan Turing</h1>"
$       endsubroutine
$!
$test_validation_errors_are_reported: subroutine
$       test post "/users" "name=&email=not-an-email"
$       assert status 422
$       assert see "The name field is required."
$       assert see "The email field must be a valid email address."
$       endsubroutine
$!
$test_an_email_address_must_be_unique: subroutine
$       test json post "/users" "name=Grace&email=grace%40example.com"
$       assert status 422
$       assert see "The email has already been taken."
$       endsubroutine
$!
$test_the_api_lists_users_as_json: subroutine
$       test get "/api/users"
$       assert ok
$       assert see """name"":""Grace Hopper"""
$       endsubroutine
$!
$test_a_missing_user_is_not_found: subroutine
$       test get "/users/99"
$       assert status 404
$       endsubroutine
$!
$test_a_user_can_be_deleted: subroutine
$       test post "/users/1" "_method=DELETE"
$       assert redirect "/users"
$       test get "/users/1"
$       assert status 404
$       endsubroutine
$!
$!+
$! Description:   Feature tests for the users resource.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
