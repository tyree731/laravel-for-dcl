$!
$! LARAVEL$SERVICE.COM - Serve an application permanently over TCP/IP.
$!
$! Usage:  @LARAVEL$ROOT:[KIT]LARAVEL$SERVICE DEFINE name app-directory -
$!                                          [port] [user] [limit]
$!         @LARAVEL$ROOT:[KIT]LARAVEL$SERVICE REMOVE name
$!         @LARAVEL$ROOT:[KIT]LARAVEL$SERVICE SHOW name
$!
$!      $ @laravel$root:[kit]laravel$service define blog dka200:[web.blog] -
$!            80 laravel 8
$!
$! ARTISAN SERVE defines a service for as long as it runs, under your own
$! user name.  This defines one in the permanent TCP/IP services database
$! instead, the way a site is put into production: TCP/IP Services starts
$! the service at every boot, and the auxiliary server creates one
$! network process per connection, running PUBLIC/INDEX.COM of the
$! application under the given user name.  Each process writes its
$! access-log line and any errors to SYS$LOGIN:<name>_RUN.LOG of that
$! user.
$!
$!      port    default 80
$!      user    default LARAVEL, a captive account with no privileges whose
$!              login directory is not the application's.  It needs read
$!              access to the application and the framework, and write
$!              access to STORAGE and DATABASE.DATA of the application.
$!      limit   default 8, the most connections served at once
$!
$! Defining or removing a service needs the privileges OPER, SYSPRV and
$! SYSNAM (a system manager's account has them).
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       sv_action = f$edit(p1, "UPCASE,TRIM")
$       sv_name = f$edit(p2, "UPCASE,TRIM")
$       sv_actions = "/DEFINE/REMOVE/SHOW/"
$       if sv_name .eqs. "" .or. sv_action .eqs. "" .or. -
           f$locate("/" + sv_action + "/", sv_actions) .ge. f$length(sv_actions)
$       then
$           write sys$error "%LARAVEL-E-USAGE, LARAVEL$SERVICE DEFINE|REMOVE|SHOW name ..."
$           status = %X10000002
$           goto exit
$       endif
$       if sv_action .nes. "SHOW" .and. -
           .not. (f$privilege("OPER") .and. f$privilege("SYSPRV") .and. -
           f$privilege("SYSNAM"))
$       then
$           write sys$error "%LARAVEL-E-NOPRIV, OPER, SYSPRV and SYSNAM are needed"
$           status = %X10000024
$           goto exit
$       endif
$       gosub 'sv_action'
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$DEFINE:
$       sv_app = p3
$       sv_port = p4
$       sv_user = f$edit(p5, "UPCASE,TRIM")
$       sv_limit = p6
$       if sv_port .eqs. ""
$       then
$           sv_port = "80"
$       endif
$       if sv_user .eqs. ""
$       then
$           sv_user = "LARAVEL"
$       endif
$       if sv_limit .eqs. ""
$       then
$           sv_limit = "8"
$       endif
$!
$!      The front controller, by its full physical name: the network
$!      process starts with none of our logical names.
$!
$       sv_device = f$parse(sv_app, , , "DEVICE", "NO_CONCEAL")
$       sv_directory = f$parse(sv_app, , , "DIRECTORY", "NO_CONCEAL")
$       sv_join = f$locate(".][", sv_directory)
$       if sv_join .lt. f$length(sv_directory)
$       then
$           sv_directory = f$extract(0, sv_join + 1, sv_directory) + -
                           f$extract(sv_join + 3, 999, sv_directory)
$       endif
$       sv_front = sv_device + (sv_directory - "]" - ">") + ".PUBLIC]INDEX.COM"
$       if f$search(sv_front) .eqs. ""
$       then
$           write sys$error "%LARAVEL-E-NOAPP, no PUBLIC/INDEX.COM in ", sv_app
$           status = %X10000002
$           return
$       endif
$       sv_drain = f$search(sv_front)
$       set noon
$       define/process/nolog sys$error nla0:
$       define/process/nolog sys$output nla0:
$       tcpip disable service 'sv_name'
$       tcpip set noservice 'sv_name'
$       deassign/process sys$error
$       deassign/process sys$output
$       set on
$       tcpip set service 'sv_name' /port='sv_port' /protocol=tcp -
            /file='sv_front' /user='sv_user' /process='sv_name' -
            /limit='sv_limit'
$       tcpip enable service 'sv_name'
$       write sys$output ""
$       write sys$output "   INFO  Service ", sv_name, " serves ", sv_app, -
            " on port ", sv_port, " as ", sv_user, "."
$       write sys$output ""
$       return
$!
$REMOVE:
$       set noon
$       tcpip disable service 'sv_name'
$       tcpip set noservice 'sv_name'
$       set on
$       write sys$output ""
$       write sys$output "   INFO  Service ", sv_name, " removed."
$       write sys$output ""
$       return
$!
$SHOW:
$       tcpip show service 'sv_name' /full
$       return
$!
$!+
$! Description:   Permanent TCP/IP service for an application.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
