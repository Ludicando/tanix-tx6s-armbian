#!/bin/bash
# Instala o serviço que dá ao Bluetooth da TX6s um endereço próprio a cada boot. Rodar NA CAIXA (ou num chroot), como root.
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "rode como root"; exit 1; }
AQUI=$(dirname "$0")
command -v btmgmt >/dev/null && command -v hciconfig >/dev/null || apt-get install -y bluez
install -m 755 "$AQUI/tx6s-bt-endereco" /usr/local/sbin/
install -m 644 "$AQUI/tx6s-bt-endereco.service" /etc/systemd/system/
if systemd-detect-virt -q --chroot 2>/dev/null; then systemctl enable tx6s-bt-endereco.service; echo "pronto (chroot): vale no próximo boot"
else systemctl daemon-reload; systemctl enable --now tx6s-bt-endereco.service; btmgmt --index 0 info </dev/null | head -2 & sleep 3; kill $! 2>/dev/null || true; hciconfig hci0 | sed -n 2,3p; fi
