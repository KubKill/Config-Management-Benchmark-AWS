# Class: puppet_test_module::test8_adhoc_uname_save
# Executes 'uname -a' and saves output to a file for Test 8.
class puppet_test_module::test8_adhoc_uname_save {
  $output_file = '/tmp/uname_a_result_puppet_test8.txt'

  exec { 'save_uname_a_output_test8':
    command => "/bin/uname -a > ${output_file}",
    path    => ['/bin/', '/usr/bin/'],
    # This will run every time the class is applied.
    # If you wanted it to run only if the file doesn't exist, use:
    # creates => $output_file,
    # But for "execute a command" test, running it is the goal.
  }
}
