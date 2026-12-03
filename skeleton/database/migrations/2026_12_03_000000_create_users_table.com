$!
$! DATABASE/MIGRATIONS/2026_12_03_000000_CREATE_USERS_TABLE.COM
$!
$! ARTISAN MIGRATE calls UP; ARTISAN MIGRATE:ROLLBACK calls DOWN.
$!
$       call 'p1'
$       exit $status
$!
$up: subroutine
$       schema create users name email /timestamps
$       exit $status
$       endsubroutine
$!
$down: subroutine
$       schema drop users
$       exit $status
$       endsubroutine
$!
$!+
$! Description:   Create the users table.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
