# /srv/salt/test1_motd_set_content.sls

set_motd_content_test1:
  file.managed:
    - name: /etc/motd
    - contents: 'System zarządzany przez SaltStack - Test 1 (zmiana motd)'
    - user: root
    - group: root
    - mode: '0644'
