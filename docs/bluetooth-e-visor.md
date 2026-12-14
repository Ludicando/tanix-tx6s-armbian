# Bluetooth e visor frontal (os dois FUNCIONAM)

Testado em 14/12/2026 na mesma TX6s (Armbian 26.11.6, kernel 6.18.67). Se você conseguir fazer algum dos dois funcionar, abra um PR.

## Bluetooth (Wi-Fi/BT AMPAK AP6330, chip Broadcom BCM4330): FUNCIONA (testado em 14/12/2026)

- **Sintoma:** o nó `bluetooth` do DT da base (`serial@5000400`, UART1 com RTS/CTS, `brcm,bcm43438-bt`) deixa o `hci_uart_bcm` adiado para sempre: `setup of GPIO device-wakeup failed: -517` (`deferred probe pending`). O Wi-Fi funciona.
- **Causa (corrigida em 14/12/2026):** o nó aponta para GPIOs do R_PIO (`PL4/PL5/PL6`), e o driver `sun50i-h616-r-pinctrl` só registra `PL0/PL1` (qualquer pedido de GPIO ali devolve `-EPROBE_DEFER`). Mas o problema não era só o kernel: **os pinos do DT da base estão errados para esta placa**. O DT do **Android original** da caixa (nós `bt`, `btlpm`, `wlan`, lido por ADB em `/sys/firmware/devicetree/base/soc@03000000/`) usa o PIO principal, banco **PG**:

  (Nomes de pino do chip: `PG19` = **P**ort **G**, linha 19 — porta G do GPIO, não tem relação com classificação indicativa.)

  | Função | Android | Pino |
  |---|---|---|
  | `bt_rst_n` (BT_REG_ON) | `bt` | `PG19` |
  | `bt_wake` (device-wake) | `btlpm` | `PG17` |
  | `bt_hostwake` | `btlpm` | `PG16` |
  | `wlan_regon` | `wlan` | `PG18` (é o `gpio-210` que o Armbian já usa no Wi-Fi: confere) |
  | `wlan_hostwake` | `wlan` | `PG15` |

  O Android ainda diz `persist.vendor.bluetooth_port = /dev/ttyS1` (UART1), `module_info = broadcom:ap6330`.
- **Overlay:** `overlay/sun50i-h616-tanix-tx6s-bt.dtso` (`compatible = "brcm,bcm4330-bt"`, `shutdown-gpios = <&pio 6 19 0>`, `device-wakeup-gpios = <&pio 6 17 0>`, `host-wakeup-gpios = <&pio 6 16 0>`). **Escrito a partir do DT do Android, ainda não testado em hardware**; use como ponto de partida e conte se funcionou. Firmware: `/lib/firmware/brcm/BCM4330B1.hcd` (já vem no `armbian-firmware`).
- **Tentativas que não funcionaram** (para não repetir): desativar o filho `bluetooth`, ligar PL4 por `/dev/mem` e usar `btattach -P bcm`: o `hci0` aparece, mas o chip não responde (`command 0xfc18 tx timeout`), porque PL4 não é o pino do chip e as escritas no R_PIO nem pegam.

## Visor frontal (relógio de LED): funciona

- O DT já traz o nó `openvfd` (`compatible = "open,vfd"`): clock em PI11, dado em PI12 (ambos no `pinctrl@300b000`, flags dreno aberto), `openvfd_display_type = <0x03000001>` = tipo `5D_7S_T95` (`0x01`) com controlador **FD650** (`0x03`), `openvfd_chars` e `openvfd_dot_bits` já preenchidos. O DT da imagem oficial não precisa de overlay para isso.
- O Armbian **não traz o módulo `openvfd`**: use `scripts/visor/instalar-visor.sh` (compila o <https://github.com/arthur-liberman/linux_openvfd> por DKMS e cria o serviço `openvfd.service`). Confirmado em 14/12/2026 no kernel 6.18.67: o visor mostra `HH:MM` (hora do sistema) e continua após reinício e atualização de kernel.
- O `Makefile` do projeto assume cross-compile; o `dkms.conf` do script chama o kbuild direto. Os headers (`linux-headers-current-sunxi64`) têm de ter a mesma versão do kernel instalado: se o `apt` só oferecer headers mais novos, atualize o kernel junto.
- Segurança: é módulo de kernel de terceiros. O código foi lido antes (só GPIO/I2C/LED/misc; sem rede, arquivos ou execução de comandos; bugs menores só alcançáveis por root). Revise você também.
- Opções do serviço: `--carousel` (relógio, data e temperatura), `-12h`, `-co` (ordem dos dígitos). Ajuste em `ExecStart=` do `openvfd.service`.

### Resultado final do Bluetooth (14/12/2026)

Com os pinos do banco PG (acima) o `hci0` aparece, mas **ainda faltavam duas coisas**, descobertas por tentativa:

1. **Sem `max-speed`.** Com `max-speed = <1500000>` o reset passava e o comando de troca de velocidade (`0xfc18`) expirava (`Failed to set baudrate`); sem ele o driver fica em 115200 e o chip carrega o firmware `brcm/BCM4330B1.hcd` normalmente (o pacote `armbian-firmware`/`linux-firmware` já traz o arquivo).
2. **Endereço próprio.** O BCM4330 vem com o endereço genérico `43:30:b1:00:00:00` e o kernel o trata como inválido: o `hci0` fica `DOWN RAW` e o `bluetoothctl` não o enxerga. Defina `local-bd-address` no overlay (bytes em ordem invertida). Sugestão: o MAC do Wi-Fi + 1.

Depois disso: `hciconfig` mostra `UP RUNNING` e `bluetoothctl scan on` lista dispositivos. A primeira tentativa de `hci0 up` logo depois de ligar às vezes expira (`0x0c03 tx timeout`); o driver tenta de novo e o chip responde.
