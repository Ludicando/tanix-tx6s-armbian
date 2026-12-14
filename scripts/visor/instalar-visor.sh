#!/bin/bash
# Relógio no visor frontal da Tanix TX6s (FD650) com o driver OpenVFD, via DKMS + systemd.
# Rodar NA CAIXA, como root. Revise o código do driver antes (é um módulo de kernel de terceiros):
#   https://github.com/arthur-liberman/linux_openvfd   (testado no commit 922550d, V1.4.7)
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "rode como root"; exit 1; }
V=1.4.7; S=/usr/src/openvfd-$V
apt-get install -y dkms build-essential git linux-headers-current-sunxi64   # a versão dos headers tem de casar com o kernel
T=$(mktemp -d); git clone -q https://github.com/arthur-liberman/linux_openvfd "$T/src"; git -C "$T/src" checkout -q 922550d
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
dkms add -m openvfd -v $V; dkms build -m openvfd -v $V; dkms install -m openvfd -v $V
make -C "$T/src" OpenVFDService CFLAGS= && install -m 755 "$T/src/OpenVFDService" /usr/local/bin/OpenVFDService
echo openvfd > /etc/modules-load.d/openvfd.conf
install -m 644 "$(dirname "$0")/openvfd.service" /etc/systemd/system/openvfd.service
systemctl daemon-reload; systemctl enable --now openvfd.service
echo "pronto: o visor deve mostrar HH:MM"
