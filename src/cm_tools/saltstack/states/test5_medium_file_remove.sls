# /srv/salt/test5_medium_file_remove.sls

remove_medium_mb_file_test5:
  file.absent:
    - name: /tmp/medium_megabyte_file_salt_test5.dat
