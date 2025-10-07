# /srv/salt/test4_small_file_distribute.sls

distribute_small_kb_file_test4:
  file.managed:
    - name: /tmp/small_kilobyte_file_salt_test4.txt
    - source: salt://files_for_dist_tests/small_kilobyte_file.txt
    - makedirs: True
    - mode: '0644'
    - user: root
    - group: root
