#!/bin/bash
# Relógio no visor frontal da Tanix TX6s (FD650) com o driver OpenVFD, via DKMS + systemd.
# Rodar NA CAIXA, como root. Revise o código do driver antes (é um módulo de kernel de terceiros):
#   https://github.com/arthur-liberman/linux_openvfd   (testado no commit 922550d, V1.4.7)
# Também serve dentro de um chroot (montar uma imagem): compila para o kernel instalado na raiz (KVER) em vez do que
# está rodando, e só habilita o serviço (sem iniciar).  KVER=6.18.67-current-sunxi64 ./instalar-visor.sh
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "rode como root"; exit 1; }
V=1.4.7; S=/usr/src/openvfd-$V
KVER=${KVER:-$(uname -r)}
EM_CHROOT=; systemd-detect-virt -q --chroot 2>/dev/null && EM_CHROOT=1
apt-get install -y dkms build-essential git linux-headers-current-sunxi64   # a versão dos headers tem de casar com o kernel
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; git clone -q https://github.com/arthur-liberman/linux_openvfd "$T/src"; git -C "$T/src" checkout -q 922550d
rm -rf "$S"; mkdir -p "$S"; cp -r "$T"/src/driver/{Makefile,*.c,*.h,controllers,protocols} "$S/"
cat > "$S/dkms.conf" <<EOT
PACKAGE_NAME="openvfd"
PACKAGE_VERSION="$V"
BUILT_MODULE_NAME[0]="openvfd"
DEST_MODULE_LOCATION[0]="/updates/dkms"
MAKE[0]="make -C /lib/modules/\${kernelver}/build M=\${dkms_tree}/\${PACKAGE_NAME}/\${PACKAGE_VERSION}/build modules"
CLEAN="true"
AUTOINSTALL="yes"
EOT
dkms status -m openvfd -v $V | grep -q . || dkms add -m openvfd -v $V
dkms build -m openvfd -v $V -k "$KVER"; dkms install -m openvfd -v $V -k "$KVER"
make -C "$T/src" OpenVFDService CFLAGS= && install -m 755 "$T/src/OpenVFDService" /usr/local/bin/OpenVFDService
echo openvfd > /etc/modules-load.d/openvfd.conf
install -m 644 "$(dirname "$0")/openvfd.service" /etc/systemd/system/openvfd.service
if [ -n "$EM_CHROOT" ]; then systemctl enable openvfd.service; echo "pronto (chroot): o visor liga no próximo boot"
else systemctl daemon-reload; systemctl enable --now openvfd.service; echo "pronto: o visor deve mostrar HH:MM"; fi
