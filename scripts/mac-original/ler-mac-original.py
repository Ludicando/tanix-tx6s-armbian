#!/usr/bin/env python3
"""Lê o MAC de fábrica do cabo que o Android da Tanix TX6s guarda cru no eMMC. OPCIONAL e silencioso.

Onde: "cofre de chaves" do Allwinner entre a GPT e a primeira partição (~6 MiB, setores 12288+). Cada chave ocupa 4 KiB (gravada duas vezes):
nome em +8 ("mac", "usid"), tamanho em +0x60 e o valor em texto em +0x64. O U-Boot do Android lê isso e passa `mac_addr=${mac}` ao kernel;
o U-Boot do Armbian não lê, e o end0 fica com um MAC gerado (02:00:...).

Sem Android no eMMC (já sobrescrito, ou outra placa) não há o que ler: sai com código 1 e SEM mensagem de erro (com -v explica).
Só lê (nunca grava) e só olha discos do tipo eMMC. Uso: ler-mac-original.py [-v] [/dev/mmcblkN]
"""
import glob, os, re, sys
args = [a for a in sys.argv[1:] if a != "-v"]
verbose = "-v" in sys.argv[1:]

def emmcs():
    for d in sorted(glob.glob("/sys/block/mmcblk[0-9]")):
        try:
            if open(d + "/device/type").read().strip() == "MMC":
                yield "/dev/" + os.path.basename(d)
        except OSError:
            pass

def procura(dev):
    try:
        with open(dev, "rb") as f:
            f.seek(12288 * 512)
            area = f.read(128 * 512)
    except OSError:
        return None
    for off in range(0, len(area) - 4095, 4096):
        b = area[off:off + 4096]
        if b[8:12] == b"mac\0":
            n = int.from_bytes(b[0x60:0x64], "little")
            if 0 < n <= 32:
                v = b[0x64:0x64 + n].decode("ascii", "ignore").strip("\0").upper()
                if re.fullmatch(r"([0-9A-F]{2}:){5}[0-9A-F]{2}", v) and v not in ("00:00:00:00:00:00", "FF:FF:FF:FF:FF:FF"):
                    return v
    return None

for dev in (args or emmcs()):
    mac = procura(dev)
    if mac:
        print(mac)
        sys.exit(0)
if verbose:
    print("nenhum MAC de fábrica encontrado (sem Android no eMMC, ou já sobrescrito)", file=sys.stderr)
sys.exit(1)
