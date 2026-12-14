#!/bin/bash
# Dois modos (na caixa, como root):
#   ./instalar-mac.sh               OPCIONAL/automático: serviço que tenta ler o MAC de fábrica do eMMC a cada boot. Sem Android no eMMC não faz nada e não dá erro.
#   ./instalar-mac.sh fixar [MAC]   grava o MAC num .link do systemd (sem argumento, lê do eMMC). USE ANTES de gravar o Armbian no eMMC, que apaga o cofre.
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "rode como root"; exit 1; }
D=$(dirname "$(readlink -f "$0")")
if [ "${1:-}" = fixar ]; then
  MAC="${2:-$("$D/ler-mac-original.py" -v)}"
  [[ "$MAC" =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ ]] || { echo "MAC inválido: $MAC"; exit 1; }
  printf '# MAC de fábrica da caixa (o mesmo da etiqueta e do Android)\n[Match]\nOriginalName=end0\n[Link]\nMACAddress=%s\n' "$MAC" > /etc/systemd/network/10-end0-mac.link
  echo "end0 passa a usar $MAC no próximo boot"
else
  install -m 755 "$D/ler-mac-original.py" /usr/local/sbin/ler-mac-original.py
  install -m 755 "$D/tx6s-mac-original.sh" /usr/local/sbin/tx6s-mac-original.sh
  install -m 644 "$D/tx6s-mac-original.service" /etc/systemd/system/tx6s-mac-original.service
  systemctl daemon-reload; systemctl enable tx6s-mac-original.service
  echo "serviço opcional instalado (age só se achar o MAC de fábrica no eMMC)"
fi
