# Diagnóstico

## A caixa não inicia pelo cartão

- **Não aperte o botão de reset** ao ligar: ele (dentro do conector AV) abre o **recovery do Android** da própria caixa, que ignora o cartão.
- Use a imagem da placa certa (`tanix-tx6s` para PMIC AXP305). A variante errada costuma dar tela preta e nenhuma rede (sem link, sem DHCP).
- A opção "update from SD" do recovery espera um `update.zip` assinado do Android: **não serve** para imagem do Armbian.
- Teste o cartão (ver abaixo): cartão com defeito faz a caixa cair no Android.
- A tela HDMI pode ficar preta mesmo com o Linux rodando. Procure a caixa na rede (leases do roteador) em vez de confiar só na tela. O Armbian minimal só usa o **cabo** por padrão; sem cabo (ou sem o overlay) configure o Wi-Fi no console (`nmtui`/`wpa_supplicant`).

## Rede depois do boot

```
ip -br link                       # a interface do cabo chama-se end0
dmesg | grep -iE 'ac200|end0|ephy|stmmac'
cat /sys/class/net/end0/carrier   # 1 = link
```

Mensagens e o que significam:

| Mensagem | Causa |
|---|---|
| `cannot attach to PHY (error: -EINVAL)` | DT oficial: PHY RMII externo que não existe (falta o overlay) |
| `cannot attach to PHY (error: -ENODEV)` | o nó do PHY está `status = "disabled"` ou o ID não é conhecido |
| `Failed to reset the dma` | DT do AC300 (mdio-mux interno) numa placa AC200; ou PHY sem clock |
| `ac200-ephy-ctl: Unable to read LED polarity setting` / `PHY address` | faltam `x-powers,led-polarity` / `phy-address` no DT |
| `pwm-clock ac200-clk: clock-frequency does not match PWM period` | `clock-frequency` tem de ser `1e9 / período` |
| `deferred probe pending: i2c: supplier ac200-clk not ready` | consequência da anterior; o `end0` nem aparece |
| MDIO lê `0x3100` em todos os registradores | o AC200 recebe clock errado (100 MHz) |

## Verificações úteis (precisam de root)

```
mount -t debugfs none /sys/kernel/debug
cat /sys/kernel/debug/clk/clk_summary | grep -iE 'ac200|emac'      # ac200-clk24 24000000, ephy-ctl-gate ligado
grep -E '^(0014|0016|6000):' /sys/kernel/debug/regmap/0-0010-AC200/registers
#   0014: 0003 (reset solto, clock do PHY ligado)   0016: 000f (IO do PHY)   6000: 5816 (EPHY_CTL esperado)
python3 - <<'PY'   # PCCR45 do PWM: com bypass e fonte de 24 MHz deve dar 0x50 (0xd0 = fonte de 100 MHz, errado)
import mmap,os,struct
m=mmap.mmap(os.open('/dev/mem',os.O_RDONLY|os.O_SYNC),0x1000,mmap.MAP_SHARED,mmap.PROT_READ,offset=0x300a000)
print(hex(struct.unpack('<I',m[0x28:0x2c])[0]))
PY
```

## Testar o cartão microSD (antes de culpar o DT)

Cartões falsificados ou com defeito são comuns e dão sintomas estranhos. Grave arquivos pseudoaleatórios até encher e releia comparando (equivale ao `f3`; `f3write/f3read` no `apt` fazem o mesmo). Cartão que aceita menos do que anuncia é falsificado; blocos que voltam diferentes indicam defeito.
