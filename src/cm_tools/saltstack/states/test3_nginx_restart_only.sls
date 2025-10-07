nginx_stop:
  service.dead:
    - name: nginx
    - onlyif: systemctl is-active nginx

nginx_start:
  service.running:
    - name: nginx
    - enable: True
    - require:
      - service: nginx_stop
