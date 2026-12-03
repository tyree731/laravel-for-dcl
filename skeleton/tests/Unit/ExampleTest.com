$!
$! TESTS/UNIT/EXAMPLE_TEST.COM - A basic unit test.
$!
$       call 'p1'
$       exit $status
$!
$test_that_true_is_true: subroutine
$       lv_t_truth = 1
$       assert true lv_t_truth
$       endsubroutine
$!
$!+
$! Description:   Example unit test for the skeleton application.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
