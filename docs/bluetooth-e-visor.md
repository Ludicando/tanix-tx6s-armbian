# Bluetooth e visor frontal (visor: FUNCIONA; Bluetooth: não)

Testado em 14/12/2026 na mesma TX6s (Armbian 26.11.6, kernel 6.18.67). Se você conseguir fazer algum dos dois funcionar, abra um PR.

## Bluetooth (Wi-Fi/BT AMPAK AP6330, chip Broadcom BCM4330)

- O DT da placa tem `serial@5000400` (UART1, com RTS/CTS) com um filho `bluetooth` (`brcm,bcm43438-bt`). O driver `hci_uart_bcm` fica adiado para sempre: `setup of GPIO device-wakeup failed: -517` (`deferred probe pending`).
- **Causa**: os GPIOs do Bluetooth estão no R_PIO (`shutdown`=PL4, `host-wakeup`=PL5, `device-wakeup`=PL6), mas o driver `sun50i-h616-r-pinctrl` deste kernel só registra **PL0 e PL1** (`/sys/kernel/debug/pinctrl/7022000.pinctrl/pins` mostra `registered pins: 2`). Qualquer pedido de GPIO nesse chip devolve `-EPROBE_DEFER` (`gpioget -c gpiochip1 5` falha com erro 517).
- Tentativa de contornar: overlay que desativa o filho `bluetooth` (a `/dev/ttyS1` aparece), ligar PL4 escrevendo no registrador do R_PIO (`0x07022000`, CFG0 em `+0x0`, DATA em `+0x10`) por `/dev/mem` e `btattach -B /dev/ttyS1 -P bcm -S 115200`. O `hci0` aparece mas o chip não responde (`command 0xfc18 tx timeout`, `Reset failed (-110)`): as escritas no R_PIO **não pegaram** (CFG0 continua `0x22`), mesmo com acesso de 32 bits.
- Caminhos possíveis: (1) corrigir o `pinctrl-sun50i-h616-r.c` para declarar PL2..PL12 (e depois conferir no Android quais pinos o BT usa de verdade: o DT da base é genérico, `bcm43438` não é o chip desta placa); (2) descobrir se o R_PIO é protegido para escrita não segura nesse SoC.
- Firmware: `/lib/firmware/brcm/BCM4330B1.hcd` já vem no pacote `armbian-firmware`.

## Visor frontal (relógio de LED): funciona

- O DT já traz o nó `openvfd` (`compatible = "open,vfd"`): clock em PI11, dado em PI12 (ambos no `pinctrl@300b000`, flags dreno aberto), `openvfd_display_type = <0x03000001>` = tipo `5D_7S_T95` (`0x01`) com controlador **FD650** (`0x03`), `openvfd_chars` e `openvfd_dot_bits` já preenchidos. O DT da imagem oficial não precisa de overlay para isso.
- O Armbian **não traz o módulo `openvfd`**: use `scripts/visor/instalar-visor.sh` (compila o <https://github.com/arthur-liberman/linux_openvfd> por DKMS e cria o serviço `openvfd.service`). Confirmado em 14/12/2026 no kernel 6.18.67: o visor mostra `HH:MM` (hora do sistema) e continua após reinício e atualização de kernel.
- O `Makefile` do projeto assume cross-compile; o `dkms.conf` do script chama o kbuild direto. Os headers (`linux-headers-current-sunxi64`) têm de ter a mesma versão do kernel instalado: se o `apt` só oferecer headers mais novos, atualize o kernel junto.
- Segurança: é módulo de kernel de terceiros. O código foi lido antes (só GPIO/I2C/LED/misc; sem rede, arquivos ou execução de comandos; bugs menores só alcançáveis por root). Revise você também.
- Opções do serviço: `--carousel` (relógio, data e temperatura), `-12h`, `-co` (ordem dos dígitos). Ajuste em `ExecStart=` do `openvfd.service`.
