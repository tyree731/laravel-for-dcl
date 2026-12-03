$!
$! LARAVEL.COM - The Laravel for DCL installer ("laravel new").
$!
$! Usage:  LARAVEL NEW directory [/NOVENDOR] [/NOMIGRATE] [/FORCE]
$!         LARAVEL VERSION
$!
$! NEW creates a new application in the subdirectory [.directory] of the
$! default directory, the way "laravel new" does:
$!
$!   1. copies the application skeleton, [.SKELETON...] of this kit
$!   2. vendors the framework into [.VENDOR.LARAVEL.FRAMEWORK...], as
$!      Composer would (/NOVENDOR leaves it out: the application then uses
$!      the system-wide copy named by the logical name LARAVEL$FRAMEWORK,
$!      which LARAVEL$STARTUP.COM defines)
$!   3. creates .ENV from .ENV.EXAMPLE and runs ARTISAN KEY:GENERATE
$!   4. runs ARTISAN MIGRATE (not with /NOMIGRATE)
$!
$! /FORCE installs over an existing directory.
$!
$! On OpenVMS, LARAVEL$STARTUP.COM (or LARAVEL$SYMBOLS.COM) defines the
$! foreign command:   $ laravel :== @LARAVEL$ROOT:[000000]LARAVEL.COM
$! Elsewhere, run it with the DCL interpreter:   dcl laravel.com new blog
$!
$! This procedure runs before any framework exists in the new
$! application, so it uses no framework helpers and parses its own
$! qualifiers.
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       on control_y then goto interrupted
$       ln_version = "0.0.1"
$       ln_here = f$environment("PROCEDURE")
$       ln_kit_device = f$parse(ln_here, , , "DEVICE")
$       ln_kit_directory = f$parse(ln_here, , , "DIRECTORY")
$       ln_action = f$edit(p1, "UPCASE,TRIM")
$       if ln_action .eqs. "VERSION" .or. ln_action .eqs. "--VERSION" .or. -
           ln_action .eqs. "/VERSION"
$       then
$           write sys$output "Laravel for DCL Installer ", ln_version
$           goto exit
$       endif
$       if ln_action .nes. "NEW"
$       then
$           gosub usage
$           status = %X10000002
$           goto exit
$       endif
$       gosub parse_qualifiers
$       if .not. status
$       then
$           goto exit
$       endif
$       gosub new
$       goto exit
$interrupted:
$       write sys$error "%LARAVEL-W-INTERRUPTED, installation interrupted"
$       status = %X10000000
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$! -------------------------------------------------------------------------
$! Internal subroutines.
$! -------------------------------------------------------------------------
$!
$usage:
$       write sys$output ""
$       write sys$output "Laravel for DCL Installer ", ln_version
$       write sys$output ""
$       write sys$output "Usage:"
$       write sys$output "  laravel new <directory> [/NOVENDOR] [/NOMIGRATE] [/FORCE]"
$       write sys$output "  laravel version"
$       write sys$output ""
$       return
$!
$! P2 is the directory; P3-P8 may hold qualifiers.
$!
$parse_qualifiers:
$       ln_name = f$edit(p2, "TRIM")
$       ln_vendor = 1
$       ln_migrate = 1
$       ln_force = 0
$       if ln_name .eqs. "" .or. f$extract(0, 1, ln_name) .eqs. "/"
$       then
$           write sys$output ""
$           write sys$output "   ERROR  Not enough arguments (missing: ""directory"")."
$           write sys$output ""
$           status = %X10000002
$           return
$       endif
$       ln_i = 2
$qualifier_loop:
$       ln_i = ln_i + 1
$       if ln_i .gt. 8
$       then
$           return
$       endif
$       ln_qualifier = f$edit(p'ln_i', "UPCASE,TRIM") - "--" - "/"
$       if ln_qualifier .eqs. ""
$       then
$           goto qualifier_loop
$       endif
$       if ln_qualifier .eqs. "NOVENDOR" .or. ln_qualifier .eqs. "NO-VENDOR"
$       then
$           ln_vendor = 0
$           goto qualifier_loop
$       endif
$       if ln_qualifier .eqs. "NOMIGRATE" .or. ln_qualifier .eqs. "NO-MIGRATE"
$       then
$           ln_migrate = 0
$           goto qualifier_loop
$       endif
$       if ln_qualifier .eqs. "FORCE" .or. ln_qualifier .eqs. "F"
$       then
$           ln_force = 1
$           goto qualifier_loop
$       endif
$       write sys$error "%LARAVEL-E-IVQUAL, unrecognized qualifier: ", p'ln_i'
$       status = %X10000002
$       return
$!
$! A subdirectory spec of the kit: lv_sub ("SKELETON") becomes
$! "device:[kit.SKELETON" (no closing bracket), allowing for a kit that
$! sits at the top of a rooted logical name ([000000]).
$!
$kit_subdirectory:
$       if ln_kit_directory .eqs. "[000000]" .or. ln_kit_directory .eqs. "<000000>"
$       then
$           ln_kit_sub = ln_kit_device + "[" + ln_sub
$       else
$           ln_kit_sub = ln_kit_device + (ln_kit_directory - "]" - ">") + "." + ln_sub
$       endif
$       return
$!
$NEW:
$!
$!      The new directory need not exist yet, so build its name from the
$!      default directory rather than asking F$PARSE (which answers ""
$!      for a directory that does not exist).
$!
$       ln_default = f$environment("DEFAULT")
$       ln_default_prefix = ln_default - "]" - ">"
$       ln_target = (ln_default - "]" - ">") + "." + ln_name + "]"
$       if f$extract(f$length(ln_default) - 8, 8, ln_default) .eqs. "[000000]"
$       then
$           ln_target = (ln_default - "000000]") + ln_name + "]"
$       endif
$       if f$locate(".", ln_name) .lt. f$length(ln_name) .or. -
           f$locate("[", ln_name) .lt. f$length(ln_name) .or. -
           f$locate(":", ln_name) .lt. f$length(ln_name)
$       then
$           write sys$error "%LARAVEL-E-BADNAME, invalid directory name: ", ln_name
$           status = %X10000002
$           return
$       endif
$       ln_directory_file = f$search(ln_name + ".DIR;1")
$       if ln_directory_file .nes. "" .and. .not. ln_force
$       then
$           write sys$output ""
$           write sys$output "   ERROR  Application already exists!"
$           write sys$output ""
$           status = %X10000002
$           return
$       endif
$       if .not. ln_vendor .and. f$trnlnm("LARAVEL$FRAMEWORK") .eqs. ""
$       then
$           write sys$error "%LARAVEL-E-NOFRAMEWORK, /NOVENDOR needs the ", -
                "system-wide framework: run SYS$STARTUP:LARAVEL$STARTUP.COM"
$           status = %X10000002
$           return
$       endif
$       gosub banner
$!
$!      1. The skeleton.
$!
$       ln_sub = "KIT"
$       gosub kit_subdirectory
$       ln_copy_tree = ln_kit_sub + "]COPY_TREE.COM"
$       ln_sub = "SKELETON"
$       ln_destination = ln_target
$       gosub copy_tree
$       if .not. status
$       then
$           return
$       endif
$!
$!      2. The framework, vendored.
$!
$       if ln_vendor
$       then
$           ln_sub = "FRAMEWORK"
$           ln_destination = (ln_target - "]" - ">") + ".VENDOR.LARAVEL.FRAMEWORK]"
$           gosub copy_tree
$           if .not. status
$           then
$               return
$           endif
$       endif
$!
$!      3. The environment file and the application key.
$!
$!      On ODS-5 the first dot of ".env.example" is escaped: ^.ENV.EXAMPLE.
$!
$       ln_env_example = ln_target + "^.ENV.EXAMPLE"
$!
$!      COPY would fill the empty name of ".ENV" from the input file's
$!      name, so the lines are copied by hand.
$!
$       if f$search(ln_env_example) .nes. ""
$       then
$           gosub make_env
$       endif
$       ln_artisan = ln_target + "ARTISAN.COM"
$       @'ln_artisan' key:generate
$!
$!      4. The database.
$!
$       if ln_migrate
$       then
$           @'ln_artisan' migrate
$       endif
$       write sys$output ""
$       write sys$output "   INFO  Application ready in [", -
            f$edit(ln_name, "LOWERCASE"), "]. ", -
            "You can start your local development using:"
$       write sys$output ""
$       write sys$output "  > set default [.", f$edit(ln_name, "LOWERCASE"), "]"
$       write sys$output "  > @artisan serve"
$       write sys$output ""
$       write sys$output "  New to Laravel for DCL? Read the AAAREADME.TXT ", -
            "of the kit, then build something unreasonable."
$       write sys$output ""
$       return
$!
$! Copy the kit's [.ln_sub...] tree to ln_destination with COPY_TREE.COM.
$!
$copy_tree:
$       gosub kit_subdirectory
$       ln_source = ln_kit_sub + "]"
$       @'ln_copy_tree' 'ln_source' 'ln_destination' laravel_copied
$       status = $status
$       ln_label = f$edit(ln_sub, "LOWERCASE") + " -> " + -
                   f$edit("[" + (ln_destination - ln_default_prefix), "LOWERCASE")
$       write sys$output f$fao("  !AS !#*. !UL files", ln_label, -
            66 - f$length(ln_label), laravel_copied)
$       delete/symbol/global laravel_copied
$       return
$!
$make_env:
$       open/read ln_in 'ln_env_example'
$       open/write ln_out 'ln_target'.ENV
$env_loop:
$       read/end_of_file=end_env_loop ln_in ln_line
$       write ln_out ln_line
$       goto env_loop
$end_env_loop:
$       close ln_out
$       close ln_in
$       return
$!
$banner:
$       write sys$output ""
$       write sys$output "   _                              _"
$       write sys$output "  | |    __ _ _ __ __ ___   _____| |   for DCL"
$       write sys$output "  | |   / _` | '__/ _` \ \ / / _ \ |"
$       write sys$output "  | |__| (_| | | | (_| |\ V /  __/ |   ", ln_version
$       write sys$output "  |_____\__,_|_|  \__,_| \_/ \___|_|   (ZeroVer: not for production)"
$       write sys$output ""
$       return
$!
$!+
$! Description:   Creates new Laravel for DCL applications.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
