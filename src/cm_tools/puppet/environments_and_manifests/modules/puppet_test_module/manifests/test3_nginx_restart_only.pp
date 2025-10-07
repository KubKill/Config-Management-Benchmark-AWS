# Class: puppet_test_module::test3_nginx_restart_only
# Forces a restart of the nginx service for Test 3.
# Assumes systemd.
class puppet_test_module::test3_nginx_restart_only {
  # First, ensure the service resource is declared so exec can notify/subscribe if needed,
  # though for this specific test, we directly command a restart.
  # This also helps if other parts of a larger catalog manage this service.
  service { 'nginx':
    ensure => running, # Make sure it's managed by Puppet for context
    enable => true,
  }

  exec { 'restart_nginx_for_test3':
    command     => '/bin/systemctl restart nginx',
    path        => ['/bin/', '/sbin/', '/usr/bin/', '/usr/sbin/'],
    refreshonly => false, # Run every time this class is applied for this specific test.
                          # In a typical scenario, this would be true and triggered by notify.
    # To make it idempotent in a test scenario where "restart" is the goal,
    # it will always run. If the goal was "ensure restarted if X changed",
    # then 'refreshonly => true' and a 'subscribe' or 'notify' mechanism is used.
    # For this test, we assume the action is "perform a restart".
    # Requires the service to be installed.
    require     => Service['nginx'], # Ensure service resource is evaluated first
  }
}
