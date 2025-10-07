# Class: puppet_test_module::test2_nginx_install
# Ensures nginx package is installed for Test 2.
class puppet_test_module::test2_nginx_install {
  package { 'nginx':
    ensure => installed,
  }
}
