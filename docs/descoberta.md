# Como chegamos nisso (para quem for adaptar a outra placa AC200)

Uma sequência de hipóteses que falharam antes de funcionar, na ordem em que aconteceram. Serve de roteiro para outras TV boxes H616/H313 com Ethernet via AC200/AC300.

1. **DT oficial**: `ethernet-phy@1` com `ethernet-phy-ieee802.3-c22` e `phy-mode = "rmii"`. O ID do PHY no endereço 1 lia `0x00000000` e `ip link set end0 up` dava `EINVAL`.
2. **Overlay do AC300** (copiado da X96Q/`tanix-tx6s-axp313` do Armbian, com `mdio-mux`, `ethernet-phy-id0044.1400` e PWM de 2 MHz): o PHY era anexado, mas `Failed to reset the dma`. O ID `0x00441400` é o mesmo do AC200 e do AC300, então só o ID não distingue.
3. **Ler o Android** (ADB, sem root) resolveu: o nó é **`ac200`** (não `ac300`), I2C3 em `0x10`, PWM 5. O AC200 age como PHY **externo** e fala por I2C: o `emac1` mantém o compatible normal e **não** usa `mdio-mux`. Os módulos `ac200`, `ac200-ephy-ctl` e `ac200-phy` já vêm no kernel do Armbian (`CONFIG_MFD_AC200=m`, `CONFIG_AC200_PHY_CTL=m`, `CONFIG_AC200_PHY=m`).
4. **DT do AC200** (modelo: patch `arm64: dts: allwinner: h6: Add AC200 EPHY nodes`, do Jernej Škrabec, no Armbian): `ac200` (MFD I2C) com filho `ac200-ephy-ctl`, calibração do efuse (`0x2c`) e bandgap (`0x30`), clock por `pwm-clock`.
5. **Propriedades obrigatórias** que o driver reclama no `dmesg`: `phy-address` (usei `1`, igual ao nó do PHY na base) e `x-powers,led-polarity`.
6. **Nó do PHY**: o `rmii_phy` da base é o mesmo `ethernet-phy@1`. Ao "desligar `&rmii_phy`" e declarar `ac200_ephy` no mesmo endereço, o nó herdava `status = "disabled"` (`ENODEV`). Solução: reaproveitar o nó, trocando `compatible` (com o ID para não precisar lê-lo antes do reset), `clocks`, `resets` e `reset-names = "phy"` (o nome `phy` é o que o núcleo MDIO procura).
7. **O clock era o último erro**: PHY ligado e configurado (registrador `0x6000 = 0x5816`) mas MDIO devolvia `0x3100` em tudo e o cabo sem link. O driver `pwm-sun50i-h616` do Armbian escolhe a **fonte de 100 MHz** para períodos ≤ 334 ns e, com `clk_bypass_output = <1>`, joga a fonte direto no pino: o AC200 recebia 100 MHz. Com período **> 334 ns** a fonte é 24 MHz. Mas `pwm-clock` exige `clock-frequency == 1e9/período` (`clock-frequency does not match PWM period`) e o `ac200-ephy-ctl` só liga `CLK_SEL` (24 MHz) se o clock do pai valer 24 MHz. Solução: `pwm-clock` de **500 ns / 2 MHz** (24 MHz reais no pino pelo bypass) → `fixed-factor-clock` **×12** → `mfd@10`.

Pistas de depuração que funcionaram: `dmesg`, o `phy_id` em `/sys/class/mdio_bus/*/*:*/`, `debugfs` de `clk_summary` e do `regmap` do AC200, e ler o registrador `PCCR45` do PWM (`0x0300a028`).

## O que NÃO foi testado

- Outras revisões da TX6s (DDR3L vs LPDDR3, AXP313): este overlay foi feito e validado numa placa AXP305 com 4 GB.
- Kernel `edge`/7.x: testado no `current` 6.18 do Armbian.
- Gigabit: o AC200 é Fast Ethernet (100 Mbit/s).
- Bluetooth e IR.

## De onde vem o MAC do cabo (achado em 14/12/2026)

O Android mostra o cabo com o MAC da etiqueta (na unidade testada, um endereço de fábrica), o Armbian usa um gerado (`02:00:...`). Rastreado no backup do eMMC: o MAC está **em texto** num cofre de chaves cru do Allwinner, nos setores 12288+ (~6 MiB, antes da primeira partição; chaves `usid` e `mac`, cada uma duplicada). O U-Boot do Android lê `mac` e passa `mac_addr=${mac}` na linha de comando; o driver `sunxi-addr` aplica. O Wi-Fi não usa isso (o chip tem o endereço dele, igual nos dois sistemas) e o do Bluetooth no Android é aleatório. O U-Boot do Armbian não conhece esse cofre. `scripts/mac-original/` lê o valor (antes de apagar o eMMC) e o grava num `.link` do systemd.
