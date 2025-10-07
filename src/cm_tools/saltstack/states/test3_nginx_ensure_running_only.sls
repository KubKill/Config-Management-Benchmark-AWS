# /srv/salt/test3_nginx_ensure_running_only.sls
# Ten stan "wycofuje" test restartu, po prostu upewniając się,
# że usługa nginx jest uruchomiona, bez wymuszania restartu.

nginx_service_ensured_running_test3:
  service.running:
    - name: nginx
    - enable: True # Opcjonalnie, upewnij się, że jest włączona przy starcie
