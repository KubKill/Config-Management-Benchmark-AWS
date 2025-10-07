# /srv/salt/test5_medium_file_distribute.sls

distribute_medium_mb_file_test5:
  file.managed:
    - name: /tmp/medium_megabyte_file_salt_test5.dat
    - source: salt://files_for_dist_tests/medium_megabyte_file.dat
    - makedirs: True
    - mode: '0644'
    - user: root
    - group: root
