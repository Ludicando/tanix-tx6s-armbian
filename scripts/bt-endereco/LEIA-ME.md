# Endereço do Bluetooth da TX6s (sem valor no overlay)

O BCM4330 da TX6s vem com o endereço genérico `43:30:b1:00:00:00`. O kernel trata como inválido e o
`hci0` fica `DOWN RAW`. Em vez de escrever o endereço no overlay (que faria cada pessoa editar o DTS),
este serviço o define no boot pelo `btmgmt`, a partir do MAC do Wi-Fi da própria caixa com o bit "administrado localmente" ligado (E0 vira E2). Assim o endereço não cai na faixa do fabricante e continua único por caixa.

Instalação (na caixa, como root):

    install -m 755 tx6s-bt-endereco /usr/local/sbin/
    install -m 644 tx6s-bt-endereco.service /etc/systemd/system/
    systemctl daemon-reload
    systemctl enable --now tx6s-bt-endereco.service
    btmgmt --index 0 info | head -3      # addr deve ser o do Wi-Fi com E0 trocado por E2

Pegadinhas:
- Não é preciso `local-bd-address` no overlay. Se houver, ele vence e o serviço só repete o valor.
- O bit de administrado localmente (0x02) é o correto para endereço gerado fora da faixa do fabricante.
  O endereço é único por caixa porque sai do MAC do Wi-Fi de cada uma.
- O `btmgmt public-addr` some no reinício do adaptador; por isso o serviço roda a cada boot.
