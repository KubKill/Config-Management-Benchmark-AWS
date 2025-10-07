# /srv/salt/test6_nginx_full_remove.sls

nginx_service_stopped_disabled_test6:
  service.dead:
    - name: nginx
    - enable: False

nginx_index_html_absent_test6:
  file.absent:
    - name: /var/www/html/index.html
    - require:
      - service: nginx_service_stopped_disabled_test6

# Upewnij się, że pakiet jest usuwany na końcu
nginx_package_removed_test6:
  pkg.removed:
    - name: nginx
    - require:
      - service: nginx_service_stopped_disabled_test6 # Upewnij się, że usługa jest martwa
      - file: nginx_index_html_absent_test6 # Upewnij się, że plik jest usunięty
