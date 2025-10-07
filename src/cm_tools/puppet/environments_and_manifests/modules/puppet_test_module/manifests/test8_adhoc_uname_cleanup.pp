# Class: puppet_test_module::test8_adhoc_uname_cleanup
# Removes the uname output file for Test 8 rollback.
class puppet_test_module::test8_adhoc_uname_cleanup {
  file { '/tmp/uname_a_result_puppet_test8.txt':
    ensure => absent,
  }
}
