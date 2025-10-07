# Class: puppet_test_module::test4_small_file_distribute
# Distributes a small file for Test 4.
class puppet_test_module::test4_small_file_distribute {
  file { '/tmp/small_kilobyte_file_puppet_test4.txt':
    ensure  => file,
    source  => 'puppet:///modules/puppet_test_module/small_kilobyte_file.txt',
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
  }
}
