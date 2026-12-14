> **Status (14/12/2026): PR <https://github.com/armbian/build/pull/11869> aprovado por `igorpecovnik`, checagens verdes, `MERGEABLE`.** Pedido de `EvilOlaf`/`igorpecovnik` atendido: o mesmo overlay também em `sunxi-7.3` (commit `442c3cf`), **sem teste de boot em kernel 7.x**. Se o 7.3 mostrar diferença, comentar no PR.

# Contribuir para o Armbian

Onde a mudança entra: <https://github.com/armbian/build>.

- Placa: `config/boards/tanix-tx6s.conf` (mantenedor listado: `lagosproject`).
- Arquivo novo: `patch/kernel/archive/sunxi-6.18/overlay_64/sun50i-h616-tanix-tx6s-ac200-eth.dtso` (este repositório: `overlay/sun50i-h616-tanix-tx6s-ac200-eth.dtso`).
- Registrar no `patch/kernel/archive/sunxi-6.18/overlay_64/Makefile` (lista `dtb-$(CONFIG_ARCH_SUNXI)`): `sun50i-h616-tanix-tx6s-ac200-eth.dtbo \`
- Repetir para `sunxi-7.3` (e `sunxi-6.12` se aplicável) depois de testar nesses kernels.
- Antes: ler o `CONTRIBUTING.md` do repositório, abrir uma **issue** (ou perguntar no fórum do Armbian na seção "Allwinner CPU Boxes") descrevendo a placa e pedindo para o mantenedor opinar entre overlay e novo DT da placa.

Por que overlay e não alterar o DT `tanix-tx6s`: existem TX6s com PHY RMII externo de verdade (o DT oficial foi escrito para elas); trocar o DT quebraria essas. O overlay é opt-in (`overlays=tanix-tx6s-ac200-eth`).

## Passos

```
git clone https://github.com/<seu-usuario>/build && cd build
git checkout -b tanix-tx6s-ac200-eth
cp <este-repo>/overlay/sun50i-h616-tanix-tx6s-ac200-eth.dtso patch/kernel/archive/sunxi-6.18/overlay_64/
# editar o Makefile da mesma pasta (ordem alfabética, perto dos outros sun50i-h616-*)
./compile.sh build BOARD=tanix-tx6s BRANCH=current RELEASE=trixie BUILD_MINIMAL=yes   # confere se o dtso compila
git add -A && git commit -s -m "sunxi: tanix-tx6s: add AC200 Ethernet overlay"
git push -u origin tanix-tx6s-ac200-eth      # e abrir o PR pela página do GitHub
```

Para a descrição do PR, use o texto abaixo.

---

**Title:** `sunxi-6.18: add tanix-tx6s-ac200-eth overlay (AC200 Fast Ethernet on AXP305 TX6s)`

**Description**

Some Tanix TX6s boxes (Allwinner H616, AXP305 PMIC) have the Ethernet PHY inside the co-packaged AC200, not a plain external RMII PHY. The `tanix-tx6s` board DT describes an external PHY at MDIO address 1, so on these units the wired Ethernet never comes up:

```
dwmac-sun8i 5030000.ethernet end0: validation of rmii ... failed: -EINVAL
dwmac-sun8i 5030000.ethernet end0: cannot attach to PHY (error: -EINVAL)
```

The stock Android on the box describes it as node `ac200` (I2C3 @0x10, `tv_pwm_ch = 5`), EMAC1 `rmii`, `rx-delay 31`, `tx-delay 7`, no `phy-rst`.

This adds an opt-in overlay (`overlays=tanix-tx6s-ac200-eth`) that:

- enables I2C3 (PA10/PA11 pinctrl, missing in the base) and describes the AC200 MFD + `ac200-ephy-ctl` (needs `phy-address` and `x-powers,led-polarity`), eFuse calibration (0x2c) and bandgap (0x30);
- re-uses the existing `rmii_phy` node (`ethernet-phy@1`) with the AC200 EPHY ID, `clocks`/`resets` from `ac200-ephy-ctl` and `reset-names = "phy"`;
- generates the 24 MHz CLK_IN with PWM5: the Allwinner PWM driver selects the 100 MHz source for periods <= 334 ns (with `clk_bypass_output` the pin then carries 100 MHz and every MDIO read returns 0x3100), so a 500 ns / 2 MHz `pwm-clock` is chained to a `fixed-factor-clock` x12 so that `ac200-ephy-ctl` sees 24 MHz.

The AC200 behaves as an external RMII PHY, so EMAC1 keeps `allwinner,sun50i-h616-emac` and no `mdio-mux` is used (that scheme is for the H618 AC300, as in `tanix-tx6s-axp313`).

**Tested** on a TX6s (H616, 4 GB, AXP305, stock Android 10), Armbian 26.11 `current` 6.18.65, Debian 13 minimal: `end0` `Link is Up - 100Mbps/Full`, DHCP, ping. Writeup and diagnosis: <URL deste repositório>.

**Not tested:** other TX6s revisions (AXP313 uses the AC300 DT already), `edge`/7.x kernels.

(Sign-off com `-s`, nome e e-mail reais do autor do commit.)


## Segundo PR: Bluetooth (14/12/2026) — **mesclado em 14/12/2026**

**Estado: aprovado e mesclado** pelo mantenedor no mesmo dia (commit `6062fdb16` na `main` do `armbian/build`). O PR de rede (#11869) segue aberto, aprovado, aguardando a mesclagem.

https://github.com/armbian/build/pull/11880 — corrige o nó `bluetooth` do DT da placa (`sun50i-h616-tanix-tx6s.dts`, `sunxi-6.18` e `sunxi-7.3`): `brcm,bcm4330-bt`, pinos `PG17/PG16/PG19` e sem `max-speed`. Antes foi conferido que não havia issue nem PR sobre o assunto. Limitação declarada no PR: o endereço do chip (`btmgmt -i 0 public-addr` ou `local-bd-address`). O `sunxi-7.3` não foi testado em boot e o `tanix-tx6s-axp313` não foi tocado.
