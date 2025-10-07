# /srv/salt/test2_nginx_remove.sls

# Krok 1: Usunięcie pakietu nginx wraz z jego plikami konfiguracyjnymi.
purge_nginx_package:
  pkg.purged:
    - name: nginx
    # Dodanie głównych pakietów towarzyszących jest dobrą praktyką
    - pkgs:
      - nginx
      - nginx-common
      - nginx-core

# Krok 2: Usunięcie niepotrzebnych już, osieroconych zależności.
# Uruchomi się dopiero po pomyślnym zakończeniu kroku 1.
cleanup_osieroconych_zaleznosci:
  cmd.run:
    - name: apt-get autoremove -y
    - require:
      - pkg: purge_nginx_package

# Krok 3: Czyszczenie lokalnego cache'u pakietów apt.
# Uruchomi się dopiero po pomyślnym zakończeniu kroku 2 (autoremove).
cleanup_apt_cache:
  cmd.run:
    - name: apt-get clean
    - require:
      - cmd: cleanup_osieroconych_zaleznosci

cleanup_apt_lists:
  cmd.run:
    - name: rm -rf /var/lib/apt/lists/*
