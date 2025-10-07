# Środowisko: test3_nginx_restart_remove
node default {
  include puppet_test_module::test3_nginx_ensure_running_only
}
