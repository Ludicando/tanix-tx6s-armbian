# Tanix TX6s no Armbian: cabo de rede, Bluetooth e relógio no visor

A TV box **Tanix TX6s** (Allwinner H616, 4 GB) roda o Armbian pelo cartão microSD, mas na imagem oficial **três coisas não funcionam** em parte das placas. Este repositório tem a correção de cada uma, o passo a passo e o que descobrimos pelo caminho:

| # | Problema na imagem oficial | Correção | Estado |
|---|---|---|---|
| 1 | **O cabo de rede não sobe** (`end0` sem PHY) | overlay `overlay/sun50i-h616-tanix-tx6s-ac200-eth.dtso` | funciona; enviado ao Armbian (PR aprovado) |
| 2 | **Bluetooth morto** (`hci0` nem aparece) | overlay `overlay/sun50i-h616-tanix-tx6s-bt.dtso` | funciona (testado em 14/12/2026) |
| 3 | **Visor frontal apagado** (sem relógio) | `scripts/visor/instalar-visor.sh` (driver OpenVFD por DKMS) | funciona (testado em 14/12/2026) |

> Testado em 14/12/2026 (overlay em formato de fragmentos do Armbian, validado na própria caixa): Armbian 26.11 (Debian 13 "trixie", kernel 6.18.65 e depois 6.18.67; Bluetooth e visor só no 6.18.67), TX6s com PMIC **AXP305**, 4 GB de RAM, Android 10 de fábrica. Resultado: `end0` com `Link is Up - 100Mbps/Full` e IPv4 por DHCP. O Wi-Fi (Broadcom/AMPAK) já funcionava.

## 1. Cabo de rede (Ethernet)

### O sintoma

Com a imagem oficial `tanix-tx6s` (Debian 13 minimal) o sistema inicia, o Wi-Fi funciona, mas:

```
dwmac-sun8i 5030000.ethernet end0: validation of rmii ... failed: -EINVAL
dwmac-sun8i 5030000.ethernet end0: cannot attach to PHY (error: -EINVAL)
$ ip link set end0 up
Invalid argument
```

### A causa

O DT oficial descreve um PHY RMII externo comum no endereço MDIO 1. Nessa placa o PHY é o **AC200** (chip auxiliar que o Android chama de `ac200`, em I2C3 `0x10`), que age como PHY externo mas é controlado por I2C e precisa de um **clock de 24 MHz** gerado pelo PWM. Sem declarar isso, o kernel não acha o PHY (ou o acha sem clock).

### Como usar

1. **Descubra se a sua placa é essa** ([docs/identificar-sua-variante.md](docs/identificar-sua-variante.md)): no Android, `ac200` no I2C3 e PMIC `axp806`.
2. **Baixe a imagem** oficial: <https://www.armbian.com/boards/tanix-tx6s> (use a `Trixie_current_minimal` da placa `tanix-tx6s`; a variante `tanix-tx6s-axp313` é para outro PMIC).
3. **Grave o cartão** (`dd`, balenaEtcher, ou [scripts/gravar-cartao-sem-root.py](scripts/gravar-cartao-sem-root.py) se não tiver sudo).
4. Ligue a caixa **com o cartão no slot, sem apertar o botão de reset** (o reset dentro do conector AV abre o recovery do Android e ignora o cartão). Se a sua não iniciar pelo cartão, veja [docs/diagnostico.md](docs/diagnostico.md).
5. Acesse pelo Wi-Fi (configure no primeiro login) e instale os overlays (cabo e Bluetooth; só o cabo: passe `overlay/sun50i-h616-tanix-tx6s-ac200-eth.dtso` como argumento):

```
git clone <este repositório> && cd tanix-tx6s-armbian
sudo ./scripts/instalar-overlay.sh
sudo reboot
```

6. Confira: `ip -br link show end0`, `dmesg | grep -iE 'ac200|end0'` (deve aparecer `Link is Up - 100Mbps/Full`).

Para desfazer: tire `tx6s-ac200` de `user_overlays=` em `/boot/armbianEnv.txt` (há cópia em `/boot/armbianEnv.txt.antes-overlays`).

### Pegadinhas (para quem for mexer no DT)

Estão explicadas em [docs/descoberta.md](docs/descoberta.md). Resumo:

- É **AC200**, não AC300: o `mdio-mux` e o PHY interno do DT da X96Q / `tanix-tx6s-axp313` **não** servem aqui (`Failed to reset the dma`).
- O `i2c3` da base não tem `pinctrl`; o `ac200-ephy-ctl` exige `phy-address` e `x-powers,led-polarity`.
- O PHY **já existe** na base (`rmii_phy`, `ethernet-phy@1`): desligar esse nó desliga o PHY novo.
- **O clock tem de ser 24 MHz**: período do PWM ≤ 334 ns → fonte de 100 MHz (PHY responde `0x3100` em tudo e fica sem link); > 334 ns → 24 MHz. Por isso `pwm-clock` de 500 ns / 2 MHz + `fixed-factor-clock` ×12.

## 2. Bluetooth (AMPAK AP6330 = Broadcom BCM4330)

### O sintoma

O Wi-Fi funciona, mas o Bluetooth não: `hciconfig` não mostra nada e o `dmesg` fica em `setup of GPIO device-wakeup failed: -517` (`deferred probe pending`).

### A causa

O DT oficial copia para o nó `bluetooth` (UART1, `serial@5000400`) pinos genéricos do **R_PIO** (`PL4/PL5/PL6`). Nesta placa eles não são os do chip, e o driver `sun50i-h616-r-pinctrl` só registra `PL0`/`PL1`, daí o `-517` eterno. Os pinos de verdade estão no DT do Android da própria caixa, no banco **PG** do PIO principal: `BT_REG_ON` = `PG19`, `device-wake` = `PG17`, `host-wake` = `PG16`. Mesmo com os pinos certos faltavam **duas coisas**, descobertas por tentativa:

- **Sem `max-speed`.** Com `max-speed = <1500000>` o reset passa e a troca de velocidade (`0xfc18`) expira (`Failed to set baudrate`). Sem a linha, o driver fica em 115200 e o chip carrega o firmware `brcm/BCM4330B1.hcd`.
- **Endereço próprio.** O BCM4330 vem com o endereço genérico `43:30:b1:00:00:00`, que o kernel trata como inválido: o `hci0` fica `DOWN RAW` e o `bluetoothctl` não o enxerga. É preciso dar um endereço: com `local-bd-address` no overlay, **ou** por programa, sem tocar no DT: `sudo btmgmt -i 0 public-addr XX:XX:XX:XX:XX:XX` (o `hci0` passa a `UP RUNNING`; precisa repetir a cada boot, por exemplo num serviço do systemd).

### Como usar

1. Na caixa, como root: `sudo ./scripts/instalar-overlay.sh` (instala os overlays do cabo e do Bluetooth e põe os dois em `user_overlays=`; para só o Bluetooth: `sudo ./scripts/instalar-overlay.sh overlay/sun50i-h616-tanix-tx6s-bt.dtso`).
2. Endereço próprio, a cada boot: o serviço de [scripts/bt-endereco/](scripts/bt-endereco/LEIA-ME.md) (deriva do MAC do Wi-Fi de cada caixa; nada a editar). Depois, `reboot`.
3. Confira: `hciconfig` mostra `UP RUNNING` e `bluetoothctl scan on` lista dispositivos. Se a primeira tentativa logo depois de ligar expirar (`0x0c03 tx timeout`), o driver tenta de novo e o chip responde.

Para desfazer: tire `tx6s-bt` de `user_overlays=`. Detalhes e o caminho das descobertas em [docs/bluetooth-e-visor.md](docs/bluetooth-e-visor.md).

## 3. Relógio no visor frontal (controlador FD650)

### O sintoma

O visor de LED da frente fica **apagado** com o Armbian (no Android ele mostra a hora).

### A causa

O DT já descreve o visor (nó `openvfd`: clock em `PI11`, dado em `PI12`, tipo `5D_7S_T95` com controlador **FD650**), mas o Armbian **não traz o módulo de kernel `openvfd`** que o usa.

### Como usar

Na caixa, como root: `sudo ./scripts/visor/instalar-visor.sh`. Ele compila o <https://github.com/arthur-liberman/linux_openvfd> (commit `922550d`) por **DKMS** e cria o serviço `openvfd.service`; o visor passa a mostrar `HH:MM`. Pré-requisito: os headers (`linux-headers-current-sunxi64`) precisam ter a mesma versão do kernel instalado; se o `apt` só oferecer headers mais novos, atualize o kernel junto.

- **Segurança:** é módulo de kernel de terceiros. O código foi lido (só GPIO/I2C/LED/misc; sem rede, arquivos nem execução de comandos), mas revise você também.
- Opções do serviço (em `ExecStart=` do `openvfd.service`): `--carousel` (relógio, data e temperatura), `-12h`, `-co` (ordem dos dígitos).
- Para desfazer: `systemctl disable --now openvfd` e `dkms remove openvfd/1.4.7 --all`.

## Outros achados (opcionais)

- **Gravar no eMMC** (e tirar o cartão), com backup do Android antes: [docs/instalar-no-emmc.md](docs/instalar-no-emmc.md).
- **Atualizar** o Armbian (kernel, DT, DKMS) sem perder cabo, Bluetooth e visor, e voltar atrás se o kernel novo não subir: [docs/atualizar.md](docs/atualizar.md).
- **Android original** (mapa do eMMC, botão de reset, DRM/Widevine): [docs/android-original.md](docs/android-original.md).
- **MAC de fábrica do cabo** (o da etiqueta/Android): está cru no eMMC; `scripts/mac-original/` o lê de forma opcional e silenciosa. Ver [docs/descoberta.md](docs/descoberta.md).
- **Portas USB**: todas USB 2.0 (o H616 não tem USB 3), mesmo a azul. Ver [docs/identificar-sua-variante.md](docs/identificar-sua-variante.md).

## Contribuir de volta

O overlay do cabo já foi enviado ao **Armbian** (PR de rede abaixo), e a correção do Bluetooth em outro PR (<https://github.com/armbian/build/pull/11880>, **aprovado e mesclado em 14/12/2026**). O visor fica só aqui, por depender de um módulo de terceiros: PR <https://github.com/armbian/build/pull/11869> (aprovado por um mantenedor; `sunxi-6.18` e `sunxi-7.3`). Notas em [upstream/PR-armbian.md](upstream/PR-armbian.md).

## Licença

O overlay: `GPL-2.0+ OR MIT` (como os DTs do kernel). O resto: MIT. Veja [LICENSE](LICENSE).
