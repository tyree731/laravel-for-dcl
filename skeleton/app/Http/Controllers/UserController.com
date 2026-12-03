$!
$! APP/HTTP/CONTROLLERS/USERCONTROLLER.COM - A resource controller.
$!
$! The router passes the method as P1; route parameters such as ID are
$! already local symbols.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       call 'p1'
$       status = $status
$       exit status + (0 * f$verify(old_verify))
$!
$! GET /users
$!
$index: subroutine
$       model all users User
$       view users.index
$       exit $status
$       endsubroutine
$!
$! GET /users/{id}
$!
$show: subroutine
$       model find_or_fail user User 'id'
$       view users.show
$       exit $status
$       endsubroutine
$!
$! POST /users
$!
$store: subroutine
$       validate name  "required|string|max:50" -
                 email "required|email|unique:users,email"
$       name = validated_name
$       email = validated_email
$       model create user User name email
$       logger info "User ''user_id' created"
$       redirect /route=users.show 'user_id'
$       exit $status
$       endsubroutine
$!
$! DELETE /users/{id}
$!
$destroy: subroutine
$       model find_or_fail user User 'id'
$       model delete User 'id'
$       redirect /route=users.index
$       exit $status
$       endsubroutine
$!
$! GET /api/users - the same data as JSON.
$!
$api_index: subroutine
$       model all users User
$       response json /collection=users
$       exit $status
$       endsubroutine
$!
$!+
$! Description:   Lists, shows, creates and deletes users.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
