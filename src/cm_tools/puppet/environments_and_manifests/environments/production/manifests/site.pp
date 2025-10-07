# /etc/puppetlabs/code/environments/production/manifests/site.pp

# Definicja węzła dla Twojego konkretnego agenta
# Zastąp '<nazwa_twojego_agenta>' rzeczywistą nazwą certyfikatu (certname) Twojego agenta.
# Na przykład: 'agent1.example.com' lub 'ip-172-31-10-20.ec2.internal'
node 'ip-172-31-44-78.eu-north-1.compute.internal' {
  
  notify { "Konfiguracja dla węzła ${trusted['certname']} jest stosowana!": }

  # 1. Utwórz plik testowy
  file { '/tmp/puppet_test_file.txt':
    ensure  => file,                                           # Upewnij się, że to plik
    content => "Ten plik został utworzony przez Puppet!\nAgent: ${trusted['certname']}\n", # Zawartość pliku
    owner   => 'root',                                         # Właściciel
    group   => 'root',                                         # Grupa
    mode    => '0644',                                         # Uprawnienia
  }

  # 2. Zainstaluj pakiet (np. figlet - mały i nieszkodliwy)
  # Upewnij się, że pakiet 'figlet' jest dostępny w repozytoriach Twojego agenta
  # lub zmień na inny prosty pakiet, np. 'tree' lub 'htop'.
  package { 'figlet':
    ensure => installed, # Upewnij się, że pakiet jest zainstalowany
  }

  # (Opcjonalnie) Możesz dodać powiadomienie na końcu
  notify { "Zakończono stosowanie testowej konfiguracji dla ${trusted['certname']}.": }
}

# (Opcjonalnie, ale dobra praktyka) Dodaj domyślną definicję węzła
# dla wszystkich innych agentów, które mogą się połączyć,
# aby nie otrzymywały błędów, że nie ma dla nich konfiguracji.
node default {
  notify { "Węzeł ${trusted['certname']} używa domyślnej, pustej konfiguracji.": }
  # Tutaj możesz umieścić podstawową, wspólną konfigurację dla wszystkich, np.
  # include base_profile
}
