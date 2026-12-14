#!/bin/bash
# Opcional: se o eMMC ainda tem o Android original, usa o MAC de fábrica no end0. Nunca falha o boot.
# Respeita um MAC já definido à mão (.link/NetworkManager): só age se não existir /etc/systemd/network/10-end0-mac.link.
[ -e /etc/systemd/network/10-end0-mac.link ] && exit 0
[ -d /sys/class/net/end0 ] || exit 0
MAC=$(/usr/local/sbin/ler-mac-original.py 2>/dev/null) || exit 0
[ -n "$MAC" ] || exit 0
[ "$(cat /sys/class/net/end0/address)" = "$(echo "$MAC" | tr A-F a-f)" ] && exit 0
ip link set dev end0 down 2>/dev/null; ip link set dev end0 address "$MAC" 2>/dev/null; ip link set dev end0 up 2>/dev/null
exit 0
