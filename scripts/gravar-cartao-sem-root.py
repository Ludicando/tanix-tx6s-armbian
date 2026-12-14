#!/usr/bin/env python3
"""Grava uma imagem (.img) num cartão/pendrive removível SEM sudo, pelo udisks (polkit libera o usuário local),
e confere por sha256 relendo o cartão. Desmonte antes (udisksctl unmount -b /dev/sdX1).

Uso: python3 gravar-cartao-sem-root.py imagem.img /org/freedesktop/UDisks2/block_devices/sdX
CONFIRA o disco com lsblk: tudo no disco é apagado. Requer python3-gi (apt install python3-gi).
"""
import sys, os, hashlib
import gi
from gi.repository import Gio, GLib

img, obj = sys.argv[1], sys.argv[2]
bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)

def abre(modo):
    r, fl = bus.call_with_unix_fd_list_sync(
        "org.freedesktop.UDisks2", obj, "org.freedesktop.UDisks2.Block", "OpenDevice",
        GLib.Variant("(sa{sv})", (modo, {"flags": GLib.Variant("i", os.O_SYNC if modo == "w" else 0)})),
        GLib.VariantType("(h)"), Gio.DBusCallFlags.NONE, 60000, None, None)
    return fl.get(r.unpack()[0])

tam = os.path.getsize(img); B = 4 * 1024 * 1024
h = hashlib.sha256()
with open(img, "rb") as f, os.fdopen(abre("w"), "wb", buffering=0) as d:
    feito = 0
    while b := f.read(B):
        h.update(b); d.write(b); feito += len(b)
        if (feito // B) % 64 == 0:
            print(f"{feito * 100 // tam}%", flush=True)
    os.fsync(d.fileno())
print("gravado; conferindo...", flush=True)
h2 = hashlib.sha256(); falta = tam
with os.fdopen(abre("r"), "rb", buffering=0) as d:
    try: os.posix_fadvise(d.fileno(), 0, 0, os.POSIX_FADV_DONTNEED)
    except Exception: pass
    while falta:
        b = d.read(min(B, falta))
        if not b: break
        h2.update(b); falta -= len(b)
print("imagem:", h.hexdigest()); print("cartão:", h2.hexdigest())
print("RESULTADO:", "OK" if h.digest() == h2.digest() and not falta else "DIFERENTE")
