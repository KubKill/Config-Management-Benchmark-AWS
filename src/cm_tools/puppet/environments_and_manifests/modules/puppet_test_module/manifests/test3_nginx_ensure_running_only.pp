# Class: puppet_test_module::test3_nginx_ensure_running_only
# Ensures nginx service is running and enabled for Test 3 rollback (or to ensure state).
class puppet_test_module::test3_nginx_ensure_running_only {
  service { 'nginx':
    ensure => running,
    enable => true,
  }
}
