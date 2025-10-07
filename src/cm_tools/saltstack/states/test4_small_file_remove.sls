# /srv/salt/test4_small_file_remove.sls

remove_small_kb_file_test4:
  file.absent:
    - name: /tmp/small_kilobyte_file_salt_test4.txt
