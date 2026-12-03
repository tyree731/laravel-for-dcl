$!
$! TESTS/UNIT/CONFIG_TEST.COM - The configuration repository.
$!
$       call 'p1'
$       exit $status
$!
$test_a_value_can_be_set_and_read: subroutine
$       config set "cache.ttl" "3600"
$       config get lv_t_ttl cache.ttl
$       assert equals "3600" lv_t_ttl
$       endsubroutine
$!
$test_a_missing_key_gives_the_default: subroutine
$       config get lv_t_value no.such.key "fallback"
$       assert equals "fallback" lv_t_value
$       endsubroutine
$!
$test_the_environment_overrides_a_default: subroutine
$       define/process/nolog LV_TEST_SETTING "from-logical"
$       config set "test.setting" "from-default" /env=LV_TEST_SETTING
$       deassign/process LV_TEST_SETTING
$       config get lv_t_value test.setting
$       assert equals "from-logical" lv_t_value
$       endsubroutine
$!
$test_the_application_configuration_is_loaded: subroutine
$       config get lv_t_name app.name
$       assert equals "Laravel for DCL" lv_t_name
$       endsubroutine
$!
$!+
$! Description:   Unit tests for the configuration repository.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
