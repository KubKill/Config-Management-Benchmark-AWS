# /srv/salt/test2_nginx_install.sls

nginx_package_installed_test2:
  pkg.installed:
    - name: nginx
