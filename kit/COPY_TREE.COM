$!
$! COPY_TREE.COM - Copy a directory tree, leaving out run-time files.
$!
$! Usage:  @COPY_TREE source-directory destination-directory [count-symbol]
$!
$!      $       @laravel$root:[kit]copy_tree dka100:[laravel.skeleton] -
$!                  dka200:[web.blog] laravel_copied
$!
$! Copies every file in source-directory and its subdirectories to the
$! same place under destination-directory, creating directories as they
$! are needed (COPY into a [...] tree will not create them on every
$! version of OpenVMS).  Either directory may be a rooted logical name's
$! top, as LARAVEL$ROOT:[000000].
$!
$! Left out, because an application makes them for itself or because they
$! belong to a developer's checkout rather than a kit:
$!      databases and schemas (*.DAT, *.SCHEMA), logs, *.TMP, .ENV,
$!      everything under STORAGE.FRAMEWORK and BOOTSTRAP.CACHE except the
$!      .GITIGNORE placeholders that keep those directories in a kit,
$!      kits and savesets (*.PCSI, *.PCSI$COMPRESSED, *.BCK, *.ZIP),
$!      [.GIT...] and macOS .DS_Store files.
$!
$! The number of files copied goes to the global symbol named by P3
$! (default LARAVEL_COPIED).
$!
$! This runs before any framework is configured (from LARAVEL.COM and
$! INSTALL.COM), so it uses DCL alone.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       ct_count_symbol = p3
$       if ct_count_symbol .eqs. ""
$       then
$           ct_count_symbol = "LARAVEL_COPIED"
$       endif
$       'ct_count_symbol' == 0
$       ct_source = p1
$       gosub open_directory
$       ct_source = ct_open
$       ct_destination = p2
$       gosub destination_open
$       ct_destination = ct_open
$       ct_destination_dot = ct_dot
$!
$!      The directory part of the source as F$SEARCH will answer it, to cut
$!      from each result.
$!
$       ct_source_path = f$edit(f$parse(ct_source + "]", , , "DIRECTORY"), -
                         "UPCASE") - "]" - ">"
$!
$!      The extended parse style, and quoted names, keep the case of names
$!      on an ODS-5 disk (app/Http/Controllers/UserController.com).
$!
$       ct_style = f$getjpi("", "PARSE_STYLE_PERM")
$       set noon
$       set process/parse_style=extended
$       on error then goto fail
$       ct_copied = 0
$       ct_made = "|"
$tree_loop:
$       ct_file = f$search(ct_source + "...]*.*;", 12)
$       if ct_file .eqs. ""
$       then
$           goto end_tree_loop
$       endif
$       gosub keep_file
$       if .not. ct_keep
$       then
$           goto tree_loop
$       endif
$!
$!      ".APP.MODELS" under dev:[web.blog is dev:[web.blog.APP.MODELS]; at
$!      the top of a rooted name, dev:[ takes dev:[APP.MODELS] or
$!      dev:[000000].
$!
$       ct_output_directory = ct_destination + ct_relative + "]"
$       if ct_destination_dot .eqs. ""
$       then
$           ct_output_directory = ct_destination + "000000]"
$           if ct_relative .nes. ""
$           then
$               ct_output_directory = ct_destination + -
                    f$extract(1, 999, ct_relative) + "]"
$           endif
$       endif
$       if f$locate("|" + ct_output_directory + "|", ct_made) .ge. -
           f$length(ct_made)
$       then
$           create/directory "''ct_output_directory'"
$           ct_made = ct_made + ct_output_directory + "|"
$       endif
$!
$!      Name the output file in full: COPY fills an empty name (".ENV",
$!      ".GITIGNORE") from the input otherwise.
$!
$       ct_output_file = ct_output_directory + f$parse(ct_file, , , "NAME") + -
                         f$parse(ct_file, , , "TYPE")
$       copy "''ct_file'" "''ct_output_file'"
$       ct_copied = ct_copied + 1
$       goto tree_loop
$end_tree_loop:
$       'ct_count_symbol' == ct_copied
$       goto exit
$fail:
$       status = $status
$exit:
$       if f$type(ct_style) .nes. ""
$       then
$           if ct_style .nes. "" .and. ct_style .nes. "EXTENDED"
$           then
$               set process/parse_style='ct_style'
$           endif
$       endif
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutines.
$! -------------------------------------------------------------------------
$!
$! ct_source "dev:[a.b]" (or "dev:[000000]") becomes ct_open, "dev:[a.b"
$! (or "dev:["), ready for ".sub]" or "...]" to be added.
$!
$open_directory:
$       ct_device = f$parse(ct_source, , , "DEVICE")
$       ct_directory = f$parse(ct_source, , , "DIRECTORY")
$       if ct_directory .eqs. ""
$       then
$           write sys$error "%LARAVEL-E-DNF, directory not found: ", ct_source
$           status = %X10000002
$           goto exit
$       endif
$       gosub strip_directory
$       return
$!
$! The destination need not exist, so it is taken apart as text.
$!
$destination_open:
$       ct_device = f$extract(0, f$locate("[", ct_destination), ct_destination)
$       ct_directory = ct_destination - ct_device
$       if f$locate("[", ct_destination) .ge. f$length(ct_destination)
$       then
$           ct_device = f$extract(0, f$locate("<", ct_destination), ct_destination)
$           ct_directory = ct_destination - ct_device
$       endif
$       gosub strip_directory
$       return
$!
$strip_directory:
$       if ct_directory .eqs. "[000000]" .or. ct_directory .eqs. "<000000>"
$       then
$           ct_open = ct_device + "["
$           ct_dot = ""
$       else
$           ct_open = ct_device + (ct_directory - "]" - ">")
$           ct_dot = "."
$       endif
$       return
$!
$! Decide whether ct_file is copied (ct_keep); set ct_relative, its
$! directory below the source (".APP.MODELS", or "").
$!
$keep_file:
$       ct_keep = 0
$       ct_type = f$edit(f$parse(ct_file, , , "TYPE"), "UPCASE")
$       ct_name = f$edit(f$parse(ct_file, , , "NAME"), "UPCASE")
$       ct_directory = f$edit(f$parse(ct_file, , , "DIRECTORY"), "UPCASE")
$       ct_raw = f$parse(ct_file, , , "DIRECTORY")
$       ct_relative = f$extract(f$length(ct_source_path), -
                      f$length(ct_raw) - f$length(ct_source_path) - 1, ct_raw)
$       if ct_source_path .eqs. "[" .or. ct_source_path .eqs. "<"
$       then
$!
$!          The source is the top of a rooted name: "[APP.MODELS]" or
$!          "[000000]".
$!
$           ct_relative = ct_relative - "000000"
$           if ct_relative .nes. ""
$           then
$               ct_relative = "." + ct_relative
$           endif
$       endif
$       if ct_type .eqs. ".DIR"
$       then
$           return
$       endif
$       ct_skip_types = "|.DAT|.SCHEMA|.LOG|.TMP|.PCSI|.PCSI$COMPRESSED|" + -
                        ".BCK|.ZIP|.DS_STORE|"
$       if f$locate("|" + ct_type + "|", ct_skip_types) .lt. -
           f$length(ct_skip_types)
$       then
$           return
$       endif
$       if ct_name .eqs. "" .and. ct_type .eqs. ".ENV"
$       then
$           return
$       endif
$       ct_path = f$edit(ct_relative, "UPCASE") + "."
$       if f$locate(".GIT.", ct_path) .lt. f$length(ct_path)
$       then
$           return
$       endif
$       if (f$locate(".STORAGE.FRAMEWORK.", ct_path) .lt. f$length(ct_path) -
           .or. f$locate(".BOOTSTRAP.CACHE.", ct_path) .lt. f$length(ct_path)) -
           .and. ct_type .nes. ".GITIGNORE"
$       then
$           return
$       endif
$       ct_keep = 1
$       return
$!
$!+
$! Description:   Copies a directory tree for kits and new applications.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
