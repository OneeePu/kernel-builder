- name: Bebaskan ruang disk
        run: |
          sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc \
            /opt/hostedtoolcache /usr/local/share/boost /usr/share/swift \
            /usr/local/.ghcup /usr/local/share/powershell /usr/local/julia*
          sudo docker image prune --all --force || true
          sudo apt-get clean
          sudo swapoff -a || true
          sudo rm -f /mnt/swapfile || true
          df -h /