# Class: puppet_test_module::test1_motd_remove_file
# Removes /etc/motd for Test 1 rollback.
class puppet_test_module::test1_motd_remove_file {
  file { '/etc/motd':
    ensure => absent,
  }
}
