# Class: puppet_test_module::test6_nginx_full_setup
# Performs a full nginx setup for Test 6. Also used for Test 7.
class puppet_test_module::test6_nginx_full_setup {
  package { 'nginx':
    ensure => installed,
  }

  file { '/var/www/html/index.html':
    ensure  => file,
    source  => 'puppet:///modules/puppet_test_module/index.html',
    owner   => 'www-data',
    group   => 'www-data',
    mode    => '0644',
    require => Package['nginx'],
    notify  => Service['nginx'], # Notify service on change
  }

  service { 'nginx':
    ensure  => running,
    enable  => true,
    require => Package['nginx'],
    # Subscribe can also be used here if multiple resources should trigger a restart
    # subscribe => File['/var/www/html/index.html'], # Alternative to notify
  }
}
