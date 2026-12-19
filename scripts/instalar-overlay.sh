#!/bin/bash
# Instala os overlays da TX6s no Armbian: Ethernet (AC200) e Bluetooth (AP6330). Rodar NA CAIXA, como root.
# Uso: sudo ./instalar-overlay.sh                 instala os dois
#      sudo ./instalar-overlay.sh <overlay.dtso>  só esse (o nome sai do arquivo: *ac200* = tx6s-ac200, *bt* = tx6s-bt)
# O Bluetooth precisa também de um endereço próprio: scripts/bt-endereco/.
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "rode como root (sudo)"; exit 1; }
AQUI=$(dirname "$0")
if [ $# -gt 0 ]; then LISTA=("$@"); else
  LISTA=("$AQUI/../overlay/sun50i-h616-tanix-tx6s-ac200-eth.dtso" "$AQUI/../overlay/sun50i-h616-tanix-tx6s-bt.dtso"); fi
command -v dtc >/dev/null || { echo "instalando device-tree-compiler..."; apt-get install -y device-tree-compiler; }
ENV=/boot/armbianEnv.txt
[ -f "$ENV.antes-overlays" ] || cp "$ENV" "$ENV.antes-overlays"
mkdir -p /boot/overlay-user

for DTSO in "${LISTA[@]}"; do
  [ -f "$DTSO" ] || { echo "overlay não encontrado: $DTSO"; exit 1; }
  case "$(basename "$DTSO")" in
    *ac200*) NOME=tx6s-ac200 ;;
    *bt*)    NOME=tx6s-bt ;;
    *) echo "não sei o nome de $DTSO (esperado *ac200* ou *bt*)"; exit 1 ;;
  esac
  dtc -@ -q -I dts -O dtb -o "/tmp/$NOME.dtbo" "$DTSO"
  [ -f "/boot/overlay-user/$NOME.dtbo" ] && cp "/boot/overlay-user/$NOME.dtbo" "/boot/overlay-user/$NOME.dtbo.antes"
  cp "/tmp/$NOME.dtbo" "/boot/overlay-user/$NOME.dtbo"
  if grep -q '^user_overlays=' "$ENV"; then
    grep -qE "^user_overlays=(.* )?$NOME( |$)" "$ENV" || sed -i "s/^user_overlays=\(.*\)/user_overlays=\1 $NOME/" "$ENV"
  else
    echo "user_overlays=$NOME" >> "$ENV"
  fi
  echo "instalado: $NOME"
done
grep overlay "$ENV"
sync
echo "pronto. Reinicie (reboot) e confira: ip -br link show end0 ; hciconfig hci0 ; dmesg | grep -iE 'ac200|end0|hci0'"
