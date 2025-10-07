# Class: puppet_test_module::test6_nginx_full_remove
# Rolls back the full nginx setup for Test 6. Also used for Test 7.
class puppet_test_module::test6_nginx_full_remove {
  service { 'nginx':
    ensure => stopped,
    enable => false,
  }

  file { '/var/www/html/index.html':
    ensure  => absent,
    require => Service['nginx'], # Ensure service is stopped first
  }

  package { 'nginx':
    ensure  => absent,
    require => File['/var/www/html/index.html'], # Ensure file is removed first
  }
}
