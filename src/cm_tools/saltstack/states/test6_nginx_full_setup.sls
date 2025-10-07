# /srv/salt/test6_nginx_full_setup.sls

nginx_package_installed_test6:
  pkg.installed:
    - name: nginx

nginx_index_html_present_test6:
  file.managed:
    - name: /var/www/html/index.html
    - source: salt://nginx_config_files/index.html
    - user: www-data
    - group: www-data
    - mode: '0644'
    - makedirs: True
    - require:
      - pkg: nginx_package_installed_test6

nginx_service_running_test6:
  service.running:
    - name: nginx
    - enable: True
    - require:
      - pkg: nginx_package_installed_test6
      - file: nginx_index_html_present_test6
