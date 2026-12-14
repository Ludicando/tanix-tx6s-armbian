# Como saber se a sua TX6s precisa deste overlay

A "TX6s" foi vendida com mais de uma placa. O que importa é o **chip de energia (PMIC)** e **como o Ethernet foi ligado**. No Android original dá para ler isso sem root, por ADB.

## 1. Ligue o ADB por rede (se a caixa ainda tem o Android)

Configurações → Opções do desenvolvedor → Depuração USB/ADB por rede (ou o ADB já vem aberto na porta 5555 em muitas). No PC:

```
adb connect <IP-da-caixa>:5555
adb shell getprop ro.product.model        # TX6s
adb shell getprop ro.hardware             # sun50iw9p1  (H616/H313)
```

## 2. PMIC e AC200 no barramento I2C

```
adb shell 'for d in /sys/bus/i2c/devices/*; do echo "$d $(cat $d/name 2>/dev/null)"; done'
```

- `axp806` (em `5-0036`) → PMIC **AXP305** → use a imagem `tanix-tx6s`.
- `axp1530`/AXP313 → use a imagem `tanix-tx6s-axp313` (o DT dela já usa o AC300, sem este overlay).
- `ACX00-CHIP` em `3-0010` → o chip auxiliar (**AC200/AC300**) que contém o PHY do cabo.

## 3. Nó do Ethernet e do AC200 na árvore de dispositivos do Android

```
adb shell 'ls /sys/firmware/devicetree/base/soc@03000000 | grep -E "ac200|eth@"'
```

Se existir o nó **`ac200`** (e não `ac300`), e o `eth@05030000` for `phy-mode = rmii`, este overlay é para você. Dados que confirmamos nessa placa: `ac200` com `tv_twi_addr = 0x10`, `tv_twi_id = 3`, `tv_pwm_ch = 5`; `eth@05030000` com `rx-delay = 31`, `tx-delay = 7`, sem `phy-rst`.

## 4. Sem Android (só com Armbian já gravado)

A falha do `end0` descrita no README (`cannot attach to PHY (error: -EINVAL)`) é o sinal. `i2cdetect -y 0` pode mostrar algo em `0x10` depois de ligar o I2C3 (o overlay faz isso).

## Portas USB (TX6s com H616)

Nenhuma é USB 3.0, mesmo a porta lateral azul: o H616 só tem controladores EHCI/OHCI (480 Mbit/s), sem xHCI. Verifique com `lsusb -t` (a coluna final mostra `480M`, nunca `5000M`) e com `dmesg | grep -i xhci` (vazio). Mapa na unidade testada: lateral azul = `5200000.usb`; traseiras empilhadas: de baixo = `5101000.usb`, de cima = `5311000.usb`.
