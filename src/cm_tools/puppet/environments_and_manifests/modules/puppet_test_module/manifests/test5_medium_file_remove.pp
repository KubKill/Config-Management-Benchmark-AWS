# Class: puppet_test_module::test5_medium_file_remove
# Removes the medium file for Test 5 rollback.
class puppet_test_module::test5_medium_file_remove {
  file { '/tmp/medium_megabyte_file_puppet_test5.dat':
    ensure => absent,
  }
}
