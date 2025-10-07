# Class: puppet_test_module::test1_motd_set_content
# Sets the content of /etc/motd for Test 1.
class puppet_test_module::test1_motd_set_content {
  file { '/etc/motd':
    ensure  => file,
    content => "System zarządzany przez Puppet - Test 1 (zmiana motd)\n",
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
  }
}
