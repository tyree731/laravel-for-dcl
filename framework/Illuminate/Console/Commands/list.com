$!
$! LIST.COM - ARTISAN LIST
$!
$! Usage:  ARTISAN LIST       (also ARTISAN with no command)
$!
$! Lists every command on the LARAVEL$COMMANDS search list, and the closure
$! commands of ROUTES/CONSOLE.COM, with the Description line of each
$! procedure's header block.  Commands are grouped by namespace, as in
$! Laravel.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       write sys$output ""
$       write sys$output lv_framework_name, " Framework ", lv_version
$       write sys$output ""
$       write sys$output "Usage:"
$       write sys$output "  command [options] [arguments]"
$       write sys$output ""
$       write sys$output "Options:"
$       write sys$output "  /HELP, --help       Display the list of commands"
$       write sys$output "  /qualifier=value    Command options, DCL style; --name=value also works"
$       write sys$output ""
$       write sys$output "Available commands:"
$!
$! Gather "name|description" entries; the search list may hold a command
$! twice (application first), so keep the first of each name.
$!
$       lv_ls_entries = "|"
$       lv_ls_names = "|"
$find_loop:
$       lv_ls_file = f$search("LARAVEL$COMMANDS:*.COM", 6)
$       if lv_ls_file .eqs. ""
$       then
$           goto end_find_loop
$       endif
$       lv_ls_name = f$edit(f$parse(lv_ls_file, , , "NAME"), "LOWERCASE")
$       lv_ls_underscore = f$locate("_", lv_ls_name)
$       if lv_ls_underscore .lt. f$length(lv_ls_name)
$       then
$           lv_ls_name[lv_ls_underscore, 1] := ":"
$       endif
$       if f$locate("|" + lv_ls_name + "|", lv_ls_names) .lt. f$length(lv_ls_names)
$       then
$           goto find_loop
$       endif
$       lv_ls_names = lv_ls_names + lv_ls_name + "|"
$       lv_ls_description = ""
$       open/read in 'lv_ls_file'
$describe_loop:
$       read/end_of_file=end_describe_loop in lv_ls_line
$       if f$extract(0, 15, lv_ls_line) .eqs. "$! Description:"
$       then
$           lv_ls_description = f$edit(f$extract(15, 999, lv_ls_line), "TRIM")
$       endif
$       goto describe_loop
$end_describe_loop:
$       close in
$       lv_ls_entries = lv_ls_entries + lv_ls_name + lv_us + lv_ls_description + "|"
$       goto find_loop
$end_find_loop:
$!
$! Closure commands from ROUTES/CONSOLE.COM.
$!
$       lv_ls_i = 0
$closure_loop:
$       lv_ls_name = f$element(lv_ls_i, ",", lv_console_commands)
$       lv_ls_i = lv_ls_i + 1
$       if lv_ls_name .eqs. "," .or. lv_ls_name .eqs. ""
$       then
$           goto end_closure_loop
$       endif
$       lv_ls_symbol = f$edit(lv_ls_name, "UPCASE")
$       lv_ls_colon = f$locate(":", lv_ls_symbol)
$       if lv_ls_colon .lt. f$length(lv_ls_symbol)
$       then
$           lv_ls_symbol[lv_ls_colon, 1] := "_"
$       endif
$       lv_ls_entries = lv_ls_entries + lv_ls_name + lv_us + lv_console_'lv_ls_symbol'_purpose + "|"
$       goto closure_loop
$end_closure_loop:
$!
$! Print: un-namespaced commands first, then each namespace under a
$! heading.  Selection-sort by name, as DCL has no sort for symbols.
$!
$       lv_ls_printed = "|"
$       lv_ls_namespace = ""
$print_loop:
$       lv_ls_best = ""
$       lv_ls_best_entry = ""
$       lv_ls_j = 1
$scan_loop:
$       lv_ls_entry = f$element(lv_ls_j, "|", lv_ls_entries)
$       lv_ls_j = lv_ls_j + 1
$       if lv_ls_entry .eqs. "|"
$       then
$           goto end_scan_loop
$       endif
$       if lv_ls_entry .eqs. ""
$       then
$           goto scan_loop
$       endif
$       lv_ls_name = f$element(0, lv_us, lv_ls_entry)
$       if f$locate("|" + lv_ls_name + "|", lv_ls_printed) .lt. f$length(lv_ls_printed)
$       then
$           goto scan_loop
$       endif
$!
$!      Plain names sort before namespaced ones ("about" < "make:x").
$!
$       lv_ls_key = "1" + lv_ls_name
$       if f$locate(":", lv_ls_name) .lt. f$length(lv_ls_name)
$       then
$           lv_ls_key = "2" + lv_ls_name
$       endif
$       lv_ls_best_key = "2~"
$       if lv_ls_best .nes. ""
$       then
$           lv_ls_best_key = "1" + lv_ls_best
$           if f$locate(":", lv_ls_best) .lt. f$length(lv_ls_best)
$           then
$               lv_ls_best_key = "2" + lv_ls_best
$           endif
$       endif
$       if lv_ls_key .lts. lv_ls_best_key
$       then
$           lv_ls_best = lv_ls_name
$           lv_ls_best_entry = lv_ls_entry
$       endif
$       goto scan_loop
$end_scan_loop:
$       if lv_ls_best .eqs. ""
$       then
$           goto end_print_loop
$       endif
$       lv_ls_printed = lv_ls_printed + lv_ls_best + "|"
$       lv_ls_group = ""
$       if f$locate(":", lv_ls_best) .lt. f$length(lv_ls_best)
$       then
$           lv_ls_group = f$element(0, ":", lv_ls_best)
$       endif
$       if lv_ls_group .nes. lv_ls_namespace
$       then
$           write sys$output " ", lv_ls_group
$           lv_ls_namespace = lv_ls_group
$       endif
$       write sys$output f$fao("  !24AS!AS", lv_ls_best, f$element(1, lv_us, lv_ls_best_entry))
$       goto print_loop
$end_print_loop:
$       write sys$output ""
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   List commands
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
