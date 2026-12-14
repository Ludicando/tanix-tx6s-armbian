# Tanix TX6s: cabo de rede (Ethernet) no Armbian

A TV box **Tanix TX6s** (Allwinner H616, 4 GB) roda o Armbian pelo cartão microSD, mas na imagem oficial **o cabo de rede não sobe** em parte das placas. Este repositório tem o **overlay de árvore de dispositivos** que conserta isso, o passo a passo para gravar e configurar e o que descobrimos pelo caminho.

> Testado em 14/12/2026 (overlay em formato de fragmentos do Armbian, validado na própria caixa): Armbian 26.11.3 (Debian 13 "trixie", kernel 6.18.65), TX6s com PMIC **AXP305**, 4 GB de RAM, Android 10 de fábrica. Resultado: `end0` com `Link is Up - 100Mbps/Full` e IPv4 por DHCP. O Wi-Fi (Broadcom/AMPAK) já funcionava.

## O sintoma

Com a imagem oficial `tanix-tx6s` (Debian 13 minimal) o sistema inicia, o Wi-Fi funciona, mas:

```
dwmac-sun8i 5030000.ethernet end0: validation of rmii ... failed: -EINVAL
dwmac-sun8i 5030000.ethernet end0: cannot attach to PHY (error: -EINVAL)
$ ip link set end0 up
Invalid argument
```

## A causa

O DT oficial descreve um PHY RMII externo comum no endereço MDIO 1. Nessa placa o PHY é o **AC200** (chip auxiliar que o Android chama de `ac200`, em I2C3 `0x10`), que age como PHY externo mas é controlado por I2C e precisa de um **clock de 24 MHz** gerado pelo PWM. Sem declarar isso, o kernel não acha o PHY (ou o acha sem clock).

## Como usar

1. **Descubra se a sua placa é essa** ([docs/identificar-sua-variante.md](docs/identificar-sua-variante.md)): no Android, `ac200` no I2C3 e PMIC `axp806`.
2. **Baixe a imagem** oficial: <https://www.armbian.com/boards/tanix-tx6s> (use a `Trixie_current_minimal` da placa `tanix-tx6s`; a variante `tanix-tx6s-axp313` é para outro PMIC).
3. **Grave o cartão** (`dd`, balenaEtcher, ou [scripts/gravar-cartao-sem-root.py](scripts/gravar-cartao-sem-root.py) se não tiver sudo).
4. Ligue a caixa **com o cartão no slot, sem apertar o botão de reset** (o reset dentro do conector AV abre o recovery do Android e ignora o cartão). Se a sua não iniciar pelo cartão, veja [docs/diagnostico.md](docs/diagnostico.md).
5. Acesse pelo Wi-Fi (configure no primeiro login) e instale o overlay:

```
git clone <este repositório> && cd tanix-tx6s-armbian
sudo ./scripts/instalar-overlay.sh
sudo reboot
```

6. Confira: `ip -br link show end0`, `dmesg | grep -iE 'ac200|end0'` (deve aparecer `Link is Up - 100Mbps/Full`).

Para desfazer: tire `tx6s-ac200` de `user_overlays=` em `/boot/armbianEnv.txt` (há cópia em `/boot/armbianEnv.txt.antes-ac200`).

## Pegadinhas (para quem for mexer no DT)

Estão explicadas em [docs/descoberta.md](docs/descoberta.md). Resumo:

- É **AC200**, não AC300: o `mdio-mux` e o PHY interno do DT da X96Q / `tanix-tx6s-axp313` **não** servem aqui (`Failed to reset the dma`).
- O `i2c3` da base não tem `pinctrl`; o `ac200-ephy-ctl` exige `phy-address` e `x-powers,led-polarity`.
- O PHY **já existe** na base (`rmii_phy`, `ethernet-phy@1`): desligar esse nó desliga o PHY novo.
- **O clock tem de ser 24 MHz**: período do PWM ≤ 334 ns → fonte de 100 MHz (PHY responde `0x3100` em tudo e fica sem link); > 334 ns → 24 MHz. Por isso `pwm-clock` de 500 ns / 2 MHz + `fixed-factor-clock` ×12.

## Extras desta placa (opcionais)

- **Relógio no visor frontal** (FD650, funciona): `scripts/visor/instalar-visor.sh` (DKMS + systemd). Ver [docs/bluetooth-e-visor.md](docs/bluetooth-e-visor.md).
- **MAC de fábrica do cabo** (o da etiqueta/Android): está cru no eMMC; `scripts/mac-original/` o lê de forma opcional e silenciosa. Ver [docs/descoberta.md](docs/descoberta.md).
- **Bluetooth** (funciona): overlay `overlay/sun50i-h616-tanix-tx6s-bt.dtso`, testado em 14/12/2026 (hci0 sobe, firmware `BCM4330B1.hcd`, varredura ok). Ver [docs/bluetooth-e-visor.md](docs/bluetooth-e-visor.md).
- **Portas USB**: todas USB 2.0 (o H616 não tem USB 3), mesmo a azul. Ver [docs/identificar-sua-variante.md](docs/identificar-sua-variante.md).

## Contribuir de volta

O overlay do cabo já foi enviado ao **Armbian**: PR <https://github.com/armbian/build/pull/11869> (aprovado por um mantenedor; `sunxi-6.18` e `sunxi-7.3`). Notas em [upstream/PR-armbian.md](upstream/PR-armbian.md).

## Licença

O overlay: `GPL-2.0+ OR MIT` (como os DTs do kernel). O resto: MIT. Veja [LICENSE](LICENSE).
