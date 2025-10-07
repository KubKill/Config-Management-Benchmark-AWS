# /srv/salt/test1_motd_remove_file.sls

remove_motd_file_test1:
  file.absent:
    - name: /etc/motd
