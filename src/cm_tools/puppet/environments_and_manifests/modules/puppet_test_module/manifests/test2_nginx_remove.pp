# Ensures nginx package is removed for Test 2 rollback.
# Ten manifest definiuje klasę, która całkowicie usuwa Nginx, jego zależności
# oraz czyści cache menedżera pakietów apt.
class puppet_test_module::test2_nginx_remove {

  # Krok 1: Upewnij się, że pakiet nginx jest usunięty wraz z jego plikami konfiguracyjnymi.
  # To jest punkt wyjścia dla łańcucha zależności.
  package { 'nginx':
    ensure  => 'purged',
    # Dla spójności można dodać główne pakiety towarzyszące
    # name    => ['nginx', 'nginx-common', 'nginx-core'],
  }

  # Krok 2: Uruchom 'apt-get autoremove' po usunięciu pakietu nginx.
  # Wykona się tylko wtedy, gdy pakiet nginx zostanie faktycznie usunięty.
  exec { 'apt_autoremove_after_nginx':
    command     => '/usr/bin/apt-get autoremove -y',
    path        => '/usr/bin:/bin:/usr/sbin:/sbin',
    refreshonly => true, # Wykonaj tylko, gdy otrzymasz sygnał od subskrybowanego zasobu
    subscribe   => Package['nginx'],
  }

  # Krok 3: Uruchom 'apt-get clean' po usunięciu pakietu nginx.
  # To usunie zcache'owane pliki .deb.
  # Używamy tutaj zależności 'require' od pakietu, aby upewnić się, że wykona się po nim.
  # Ale subskrypcja jest lepsza, jeśli chcemy to robić tylko wtedy, gdy coś się zmieniło.
  # Można by to zrobić na dwa sposoby, ale użyjmy spójnego z autoremove.
  exec { 'apt_clean_cache_after_nginx':
    command     => '/usr/bin/apt-get clean',
    path        => '/usr/bin:/bin:/usr/sbin:/sbin',
    refreshonly => true, # Również wykonaj tylko, gdy nginx się zmienił
    subscribe   => Package['nginx'],
  }

  # Krok 4: Usuń zcache'owane listy pakietów apt.
  # To zmusi do wykonania 'apt-get update' przy następnej instalacji.
  # Również wyzwalane przez usunięcie pakietu nginx.
  exec { 'apt_remove_lists_after_nginx':
    command     => '/bin/rm -rf /var/lib/apt/lists/*',
    path        => '/usr/bin:/bin:/usr/sbin:/sbin',
    refreshonly => true,
    subscribe   => Package['nginx'],
  }
}
