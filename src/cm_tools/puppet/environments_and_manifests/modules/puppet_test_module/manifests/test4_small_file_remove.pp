# Class: puppet_test_module::test4_small_file_remove
# Removes the small file for Test 4 rollback.
class puppet_test_module::test4_small_file_remove {
  file { '/tmp/small_kilobyte_file_puppet_test4.txt':
    ensure => absent,
  }
}
