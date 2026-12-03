$!
$! DELETE_TREE.COM - Delete a directory and everything in it.
$!
$! Usage:  @DELETE_TREE directory
$!
$!      $       @laravel$root:[kit]delete_tree sys$scratch:[laravel_ivp_1234]
$!
$! Deletes the files first, then the directories: each pass deletes the
$! directories that have become empty, so eight passes clear a tree eight
$! levels deep.  Directory files are made deletable by their owner first.
$! Used by LARAVEL$IVP.COM and BUILD_KIT.COM for their scratch trees;
$! errors (nothing to delete) are not reported.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       dt_device = f$parse(p1, , , "DEVICE")
$       dt_directory = f$parse(p1, , , "DIRECTORY")
$       if dt_directory .eqs. "" .or. dt_directory .eqs. "[000000]"
$       then
$!
$!          Nothing there, or a whole volume: refuse that.
$!
$           goto exit
$       endif
$       dt_tree = dt_device + (dt_directory - "]" - ">") + "...]"
$!
$!      The directory's own file: [A.B] is [A]B.DIR;1.
$!
$       dt_parent = dt_directory - "]" - ">"
$       dt_dot = f$length(dt_parent)
$dot_loop:
$       dt_dot = dt_dot - 1
$       if dt_dot .gt. 0 .and. f$extract(dt_dot, 1, dt_parent) .nes. "."
$       then
$           goto dot_loop
$       endif
$       if dt_dot .le. 0
$       then
$           dt_self = dt_device + "[000000]" + (dt_parent - "[" - "<") + ".DIR;1"
$       else
$           dt_self = dt_device + f$extract(0, dt_dot, dt_parent) + "]" + -
                      f$extract(dt_dot + 1, 999, dt_parent) + ".DIR;1"
$       endif
$       set noon
$       define/process/nolog sys$error nla0:
$       define/process/nolog sys$output nla0:
$       delete/nolog 'dt_tree'*.*;* /exclude=*.DIR
$       set security/protection=(o:rwed) 'dt_tree'*.DIR;*
$       dt_pass = 0
$pass_loop:
$       dt_pass = dt_pass + 1
$       if dt_pass .gt. 8
$       then
$           goto end_pass_loop
$       endif
$       delete/nolog 'dt_tree'*.*;*
$       goto pass_loop
$end_pass_loop:
$       set security/protection=(o:rwed) 'dt_self'
$       delete/nolog 'dt_self'
$       deassign/process sys$error
$       deassign/process sys$output
$       set on
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Deletes a scratch directory tree.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
