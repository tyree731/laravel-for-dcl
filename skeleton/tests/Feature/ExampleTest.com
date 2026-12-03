$!
$! TESTS/FEATURE/EXAMPLE_TEST.COM - The application answers HTTP requests.
$!
$! ARTISAN TEST finds every "$test_...: subroutine" below and calls this
$! procedure once per test, with the test's name as P1.  Each test sends
$! a simulated request through the real HTTP kernel (no network), then
$! makes assertions about the response.
$!
$       call 'p1'
$       exit $status
$!
$test_the_home_page_returns_a_successful_response: subroutine
$       test get "/"
$       assert status 200
$       assert see "Laravel for DCL"
$       endsubroutine
$!
$test_route_parameters_reach_the_view: subroutine
$       test get "/hello/Ada"
$       assert ok
$       assert see "Hello, Ada"
$       endsubroutine
$!
$test_an_optional_parameter_may_be_omitted: subroutine
$       test get "/hello"
$       assert ok
$       assert dont_see "Hello, Ada"
$       endsubroutine
$!
$test_the_health_route_is_up: subroutine
$       test get "/up"
$       assert status 200
$       assert see "Application up"
$       endsubroutine
$!
$test_an_unknown_page_is_not_found: subroutine
$       test get "/no/such/page"
$       assert status 404
$       assert see "Not Found"
$       endsubroutine
$!
$test_the_wrong_method_is_not_allowed: subroutine
$       test post "/"
$       assert status 405
$       endsubroutine
$!
$test_a_redirect_route_redirects: subroutine
$       test get "/home"
$       assert redirect "/"
$       endsubroutine
$!
$test_the_api_reports_its_status_as_json: subroutine
$       test get "/api/status"
$       assert ok
$       assert header "Content-Type" "application/json"
$       assert see """framework"":""Laravel for DCL"""
$       endsubroutine
$!
$test_the_admin_area_requires_the_application_key: subroutine
$       config set app.key "base64-test-key"
$       test get "/admin/dashboard"
$       assert status 401
$       test get "/admin/dashboard" "" "/header=(Authorization:Bearer base64-test-key)"
$       assert ok
$       assert see "Welcome, administrator."
$       endsubroutine
$!
$!+
$! Description:   Example feature tests for the skeleton application.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
