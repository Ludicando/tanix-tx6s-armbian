#!/bin/bash
# Instala o overlay do Ethernet (AC200) numa TX6s com Armbian. Rodar NA CAIXA, como root.
# Uso: sudo ./instalar-overlay.sh [caminho/do/overlay.dtso]
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "rode como root (sudo)"; exit 1; }
DTSO="${1:-$(dirname "$0")/../overlay/sun50i-h616-tanix-tx6s-ac200-eth.dtso}"
[ -f "$DTSO" ] || { echo "overlay não encontrado: $DTSO"; exit 1; }
NOME=tx6s-ac200

command -v dtc >/dev/null || { echo "instalando device-tree-compiler..."; apt-get install -y device-tree-compiler; }

dtc -@ -I dts -O dtb -o "/tmp/$NOME.dtbo" "$DTSO"
mkdir -p /boot/overlay-user
[ -f "/boot/overlay-user/$NOME.dtbo" ] && cp "/boot/overlay-user/$NOME.dtbo" "/boot/overlay-user/$NOME.dtbo.antes"
cp "/tmp/$NOME.dtbo" "/boot/overlay-user/$NOME.dtbo"

ENV=/boot/armbianEnv.txt
[ -f "$ENV.antes-ac200" ] || cp "$ENV" "$ENV.antes-ac200"
if grep -q '^user_overlays=' "$ENV"; then
  grep -q "^user_overlays=.*\b$NOME\b" "$ENV" || sed -i "s/^user_overlays=\(.*\)/user_overlays=\1 $NOME/" "$ENV"
else
  echo "user_overlays=$NOME" >> "$ENV"
fi
grep overlay "$ENV"
sync
echo "pronto. Reinicie (reboot) e confira: ip -br link show end0 ; dmesg | grep -iE 'ac200|end0'"
