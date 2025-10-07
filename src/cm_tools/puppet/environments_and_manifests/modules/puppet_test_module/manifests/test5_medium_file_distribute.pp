# Class: puppet_test_module::test5_medium_file_distribute
# Distributes a medium file for Test 5.
class puppet_test_module::test5_medium_file_distribute {
  file { '/tmp/medium_megabyte_file_puppet_test5.dat':
    ensure  => file,
    source  => 'puppet:///modules/puppet_test_module/medium_megabyte_file.dat',
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
  }
}
