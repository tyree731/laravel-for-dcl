$!
$! BUILD_KIT.COM - Build the Laravel for DCL distribution kits.
$!
$! Usage:  @[.KIT]BUILD_KIT [ALL|STAGE] [output-directory]
$!
$! Run from anywhere; the kit is the directory above this procedure, and
$! the output goes to [.DIST] of it unless another directory is given.
$!
$!   STAGE  lays out the product as PCSI wants its material:
$!              [.DIST.STAGE.LARAVEL...]   the distribution
$!              [.DIST.STAGE.SYS$STARTUP]  LARAVEL$STARTUP, LARAVEL$SHUTDOWN
$!          and writes the product description and text module made from
$!          that tree:
$!              [.DIST]LFDCL-VMS-LARAVEL-V0000-1-1.PCSI$DESC
$!              [.DIST]LFDCL-VMS-LARAVEL-V0000-1-1.PCSI$TEXT
$!          This much works anywhere, including with the DCL interpreter
$!          on Linux, macOS and Windows (see tools/make-dist.sh).
$!
$!   ALL    (the default, on OpenVMS) STAGE, then:
$!              LFDCL-VMS-LARAVEL-V0000-1-1.PCSI          PRODUCT PACKAGE
$!              LFDCL-VMS-LARAVEL-V0000-1-1.PCSI$COMPRESSED  PRODUCT COPY
$!              LARAVEL-0_0_1.BCK          BACKUP saveset of [LARAVEL...]
$!              LARAVEL-FOR-DCL-0_0_1.ZIP  if ZIP is defined as a command
$!
$! The product is architecture-independent (DCL only), so its base system
$! is VMS rather than ALPHA, I64 or X86.  Its version, V0.0-1, follows
$! ZeroVer: this is not for production, now or ever.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       bk_mode = f$edit(p1, "UPCASE,TRIM")
$       if bk_mode .eqs. ""
$       then
$           bk_mode = "ALL"
$       endif
$       if bk_mode .nes. "ALL" .and. bk_mode .nes. "STAGE"
$       then
$           write sys$error "%LARAVEL-E-BADMODE, P1 must be ALL or STAGE"
$           status = %X10000002
$           goto exit
$       endif
$       bk_producer = "LFDCL"
$       bk_base = "VMS"
$       bk_product = "LARAVEL"
$       bk_version = "V0.0-1"
$       bk_kit = "LFDCL-VMS-LARAVEL-V0000-1-1"
$       bk_dotted = "0_0_1"
$       bk_here = f$environment("PROCEDURE")
$       bk_kit_dir = f$parse(bk_here, , , "DEVICE") + -
                     f$parse(bk_here, , , "DIRECTORY")
$       bk_root_open = bk_kit_dir - ".KIT]" - ".KIT>"
$       bk_output = p2
$       if bk_output .eqs. ""
$       then
$           bk_output = bk_root_open + ".DIST]"
$       endif
$       bk_output_open = bk_output - "]" - ">"
$       bk_stage = bk_output_open + ".STAGE]"
$       bk_stage_open = bk_output_open + ".STAGE"
$       bk_copy_tree = bk_kit_dir + "COPY_TREE.COM"
$       bk_delete_tree = bk_kit_dir + "DELETE_TREE.COM"
$!
$! 1. Stage, from a clean start.
$!
$       write sys$output ""
$       write sys$output "   INFO  Building Laravel for DCL ", bk_version, "."
$       write sys$output ""
$       create/directory 'bk_output'
$       @'bk_delete_tree' 'bk_stage'
$       create/directory 'bk_stage_open'.LARAVEL]
$       create/directory 'bk_stage_open'.SYS$STARTUP]
$       bk_files = "AAAREADME.TXT,LICENSE.TXT,LARAVEL.COM"
$       bk_i = 0
$top_loop:
$       bk_file = f$element(bk_i, ",", bk_files)
$       bk_i = bk_i + 1
$       if bk_file .eqs. ","
$       then
$           goto end_top_loop
$       endif
$       copy 'bk_root_open']'bk_file' 'bk_stage_open'.LARAVEL]'bk_file'
$       goto top_loop
$end_top_loop:
$       bk_trees = "FRAMEWORK,SKELETON,TESTS,KIT"
$       bk_i = 0
$tree_loop:
$       bk_tree = f$element(bk_i, ",", bk_trees)
$       bk_i = bk_i + 1
$       if bk_tree .eqs. ","
$       then
$           goto end_tree_loop
$       endif
$       @'bk_copy_tree' 'bk_root_open'.'bk_tree'] -
            'bk_stage_open'.LARAVEL.'bk_tree'] laravel_copied
$       write sys$output f$fao("  [laravel.!AS] !#*. !UL files", -
            f$edit(bk_tree, "LOWERCASE"), 58 - f$length(bk_tree), laravel_copied)
$       goto tree_loop
$end_tree_loop:
$       delete/symbol/global laravel_copied
$       copy 'bk_kit_dir'LARAVEL$STARTUP.COM 'bk_stage_open'.SYS$STARTUP]
$       copy 'bk_kit_dir'LARAVEL$SHUTDOWN.COM 'bk_stage_open'.SYS$STARTUP]
$       write sys$output f$fao("  [sys$startup] !55*. 2 files")
$!
$! 2. The product description and its text module.
$!
$       bk_desc = bk_output_open + "]" + bk_kit + ".PCSI$DESC"
$       bk_text = bk_output_open + "]" + bk_kit + ".PCSI$TEXT"
$       gosub write_description
$       gosub write_text
$       write sys$output f$fao("  !AS !#*. DONE", f$edit(bk_kit, "LOWERCASE") + -
            ".pcsi$desc", 67 - f$length(bk_kit + ".PCSI$DESC"))
$       if bk_mode .eqs. "STAGE"
$       then
$           write sys$output ""
$           write sys$output "   INFO  Staged in ", bk_stage, "."
$           write sys$output ""
$           goto exit
$       endif
$!
$! 3. The kits proper (OpenVMS only).
$!
$       product package 'bk_product' /base_system='bk_base' -
            /producer='bk_producer' /source='bk_desc' -
            /material='bk_stage' /destination='bk_output' -
            /format=sequential /options=noconfirm /log
$       product copy 'bk_product' /base_system='bk_base' -
            /producer='bk_producer' /source='bk_output' -
            /destination='bk_output' /format=compressed /options=noconfirm
$       backup 'bk_stage_open'.LARAVEL...]*.*;* -
            'bk_output_open']LARAVEL-'bk_dotted'.BCK/save_set/log
$       if f$type(zip) .nes. ""
$       then
$           bk_default = f$environment("DEFAULT")
$           set default 'bk_stage'
$           zip "-V" -r 'bk_output_open']LARAVEL-FOR-DCL-'bk_dotted'.ZIP [.laravel...]*.*
$           set default 'bk_default'
$       else
$           write sys$output "  (ZIP is not defined as a command: no .ZIP made)"
$       endif
$       write sys$output ""
$       write sys$output "   INFO  Kits are in ", bk_output, "."
$       write sys$output ""
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: the PCSI product description.  Every directory
$! and file of the staged [LARAVEL...] tree is listed, in the order
$! F$SEARCH gives them (a directory before what it holds).
$! -------------------------------------------------------------------------
$!
$write_description:
$       open/write bk_out 'bk_desc'
$       write bk_out "--"
$       write bk_out "-- ", bk_kit, ".PCSI$DESC - Laravel for DCL ", bk_version
$       write bk_out "-- Written by [LARAVEL.KIT]BUILD_KIT.COM on ", f$time(), -
            ".  Do not edit."
$       write bk_out "--"
$       write bk_out "product ", bk_producer, " ", bk_base, " ", bk_product, " ", -
            bk_version, " full ;"
$       write bk_out ""
$       write bk_out "   information INSTALL_NOTE phase before ;"
$       write bk_out ""
$       write bk_out "   directory [LARAVEL] ;"
$       bk_stage_path = f$edit(f$parse(bk_stage, , , "DIRECTORY"), "UPCASE") - -
                        "]" - ">"
$       bk_count = 0
$desc_loop:
$       bk_file = f$search(bk_stage_open + ".LARAVEL...]*.*;", 13)
$       if bk_file .eqs. ""
$       then
$           goto end_desc_loop
$       endif
$       bk_directory = f$edit(f$parse(bk_file, , , "DIRECTORY"), "UPCASE")
$       bk_relative = "[" + (bk_directory - bk_stage_path - ".")
$       bk_name = f$edit(f$parse(bk_file, , , "NAME"), "UPCASE")
$       bk_type = f$edit(f$parse(bk_file, , , "TYPE"), "UPCASE")
$       if bk_type .eqs. ".DIR"
$       then
$           write bk_out "   directory ", bk_relative - "]", ".", bk_name, "] ;"
$       else
$           write bk_out "   file ", bk_relative, bk_name, bk_type, " ;"
$           bk_count = bk_count + 1
$       endif
$       goto desc_loop
$end_desc_loop:
$       write bk_out ""
$       write bk_out "   file [SYS$STARTUP]LARAVEL$STARTUP.COM ;"
$       write bk_out "   file [SYS$STARTUP]LARAVEL$SHUTDOWN.COM ;"
$       write bk_out ""
$       write bk_out "   execute postinstall ""@PCSI$DESTINATION:[SYS$STARTUP]", -
            "LARAVEL$STARTUP.COM PCSI$DESTINATION:[LARAVEL]"" ;"
$       write bk_out "   execute test ""@PCSI$DESTINATION:[LARAVEL.KIT]", -
            "LARAVEL$IVP.COM"" ;"
$       write bk_out ""
$       write bk_out "   information POST_INSTALL phase after ;"
$       write bk_out ""
$       write bk_out "end product ;"
$       close bk_out
$       return
$!
$! -------------------------------------------------------------------------
$! Internal subroutine: the text module, the messages PRODUCT INSTALL
$! shows for the product and for each INFORMATION statement.
$! -------------------------------------------------------------------------
$!
$write_text:
$       open/write bk_out 'bk_text'
$       write bk_out "=product ", bk_producer, " ", bk_base, " ", bk_product, " ", -
            bk_version, " full"
$       write bk_out "1 'PRODUCER"
$       write bk_out "=prompt Laravel for DCL contributors"
$       write bk_out "1 'PRODUCT"
$       write bk_out "=prompt Laravel for DCL"
$       write bk_out "1 'NOTICE"
$       write bk_out "=prompt Copyright 2026 Laravel for DCL contributors.  MIT License."
$       write bk_out "1 INSTALL_NOTE"
$       write bk_out "=prompt Laravel for DCL ", bk_version, -
            " is ZeroVer software: not for production, now or ever."
$       write bk_out "It needs OpenVMS with VSI TCP/IP Services, and an ODS-5 disk for"
$       write bk_out "its file names (.env.example, .gitignore).  The kit installs in"
$       write bk_out "[LARAVEL] of the destination, with LARAVEL$STARTUP.COM and"
$       write bk_out "LARAVEL$SHUTDOWN.COM in SYS$STARTUP.  Install on the default"
$       write bk_out "destination (SYS$COMMON:) unless you have a reason not to."
$       write bk_out "1 POST_INSTALL"
$       write bk_out "=prompt Laravel for DCL is installed; finish setting it up."
$       write bk_out "Add this line to SYS$MANAGER:SYSTARTUP_VMS.COM:"
$       write bk_out ""
$       write bk_out "     $ @SYS$STARTUP:LARAVEL$STARTUP.COM"
$       write bk_out ""
$       write bk_out "and this one to SYS$MANAGER:SYLOGIN.COM:"
$       write bk_out ""
$       write bk_out "     $ @LARAVEL$ROOT:[KIT]LARAVEL$SYMBOLS.COM"
$       write bk_out ""
$       write bk_out "If you installed somewhere other than SYS$COMMON:, give the"
$       write bk_out "directory to LARAVEL$STARTUP.COM, as  dev:[dir.LARAVEL]."
$       write bk_out "Then make an application:   $ laravel new blog"
$       close bk_out
$       return
$!
$!+
$! Description:   Builds the PCSI, BACKUP and ZIP kits.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
