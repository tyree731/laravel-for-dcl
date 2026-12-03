$!
$! TESTS/UNIT/BLADE_TEST.COM - The Blade compiler.
$!
$! Compiles TESTS/FIXTURES/SAMPLE.BLADE, runs the compiled procedure with
$! some symbols, and makes assertions about the HTML it writes.  The
$! output file becomes LV_TEST_BODY, so ASSERT SEE reads it.
$!
$       call 'p1'
$       exit $status
$!
$! Compile and render the fixture with the symbols set by the caller.
$!
$render: subroutine
$       lv_t_here = f$environment("PROCEDURE")
$       lv_t_source = f$parse(lv_t_here, , , "DEVICE") + -
                      (f$edit(f$parse(lv_t_here, , , "DIRECTORY"), "UPCASE") - ".UNIT]") + -
                      ".FIXTURES]SAMPLE.BLADE"
$       lv_t_target = "LARAVEL$APP:[STORAGE.FRAMEWORK.CACHE]BLADE_TEST.COM"
$       lv_t_output = "LARAVEL$APP:[STORAGE.FRAMEWORK.CACHE]BLADE_TEST.HTML"
$       @laravel$illuminate:BladeCompiler 'lv_t_source' 'lv_t_target'
$       open/write lv_t_html 'lv_t_output'
$       lv_out = "LV_T_HTML"
$       @'lv_t_target'
$       close lv_t_html
$       lv_test_body == lv_t_output
$       endsubroutine
$!
$! The collection the @foreach walks: records separated by LV_RS, fields
$! by LV_US, as MODEL ALL returns them.
$!
$planets: subroutine
$       planets == "Mercury" + lv_us + "0" + lv_rs + -
                   "Earth" + lv_us + "1" + lv_rs + -
                   "Mars" + lv_us + "2"
$       planets_fields == "name,moons"
$       planets_count == 3
$       endsubroutine
$!
$test_echoes_are_escaped_and_raw_echoes_are_not: subroutine
$       call planets
$       title = "Tom & Jerry"
$       raw = "<em>raw</em>"
$       count = 0
$       call render
$       assert see "<h1>Tom &amp; Jerry</h1>"
$       assert see "<p><em>raw</em></p>"
$       assert dont_see "A Blade fixture"
$       endsubroutine
$!
$test_conditionals_choose_one_branch: subroutine
$       call planets
$       title = "x"
$       raw = ""
$       count = 1
$       call render
$       assert see "<p>One</p>"
$       assert dont_see "<p>Many</p>"
$       assert dont_see "<p>None</p>"
$       assert dont_see "Should not appear"
$       endsubroutine
$!
$test_foreach_walks_a_collection: subroutine
$       call planets
$       title = "Planets"
$       raw = ""
$       count = 3
$       call render
$       assert see "<li>1. Mercury (0)</li>"
$       assert see "<li>3. Mars (2)</li>"
$       endsubroutine
$!
$test_dcl_blocks_run_inline: subroutine
$       call planets
$       title = "x"
$       raw = ""
$       count = 0
$       call render
$       assert see "<p>Hello from DCL</p>"
$       endsubroutine
$!
$!+
$! Description:   Unit tests for the Blade compiler.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
