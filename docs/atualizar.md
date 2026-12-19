# Atualizar o Armbian da TX6s sem perder cabo, Bluetooth e visor

O que este repositório instala fica fora dos pacotes do Armbian e **sobrevive às atualizações**:

| Parte | Onde fica | Numa atualização do kernel |
|---|---|---|
| Overlays `tx6s-ac200` e `tx6s-bt` | `/boot/overlay-user/*.dtbo` + `user_overlays=` no `/boot/armbianEnv.txt` | o pacote `linux-dtb-*` troca só o DT da base; os overlays são aplicados por cima dele em cada boot |
| Endereço do Bluetooth | `tx6s-bt-endereco.service` | nada muda |
| Visor (`openvfd`) | módulo DKMS | o DKMS recompila para o kernel novo, **se** os headers da mesma versão estiverem instalados |

O Armbian guarda **um kernel só** em `/boot` (o novo substitui o antigo). Por isso a cópia de `/boot` no passo 1.

## Passo a passo

```bash
# 1) guardar o /boot atual (~60 MB) para voltar sem rede, se o kernel novo não subir
sudo cp -a /boot /root/boot-$(uname -r)

# 2) ver o que vem; kernel, dtb e headers precisam vir JUNTOS e na mesma versão
sudo apt update
apt list --upgradable 2>/dev/null | grep -E 'linux-(image|dtb|headers)'
sudo apt full-upgrade

# 3) ANTES de reiniciar, conferir
dkms status                                  # openvfd "installed" também para a versão nova
ls /boot/overlay-user/                       # tx6s-ac200.dtbo tx6s-bt.dtbo
grep user_overlays /boot/armbianEnv.txt      # user_overlays=tx6s-ac200 tx6s-bt
ls /boot/vmlinuz-* /boot/dtb-*               # a versão nova

# 4) reiniciar e conferir
sudo reboot
ip -br link show end0                        # UP (Link is Up - 100Mbps/Full no dmesg)
hciconfig hci0                               # UP RUNNING, endereço diferente de 43:30:B1:00:00:00
systemctl --failed
```

Se o `apt` oferecer **headers mais novos que o kernel** (acontece quando o espelho ainda não tem tudo), espere: sem
headers da mesma versão o DKMS não compila e o visor apaga. `apt-mark hold linux-image-current-sunxi64
linux-dtb-current-sunxi64 linux-headers-current-sunxi64` segura o kernel até o espelho completar; `apt-mark unhold`
libera.

## Quando o Armbian incorporar os overlays

O overlay do Bluetooth já foi mesclado no Armbian (PR #11880) e o do cabo está em revisão (PR #11869). Quando um
kernel novo trouxer o overlay **na própria imagem** (`/boot/dtb/allwinner/overlay/`, com `overlays=` no
`armbianEnv.txt`), use **um ou outro**: aplicar o mesmo overlay duas vezes (do Armbian e de `user_overlays=`) dá
erro de nó repetido no boot. Para trocar: pôr o nome do Armbian em `overlays=`, tirar o nosso de `user_overlays=`,
reiniciar e conferir.

## Se não subir

1. Ligar com um cartão microSD com o Armbian `tanix-tx6s` (a ROM prefere o cartão).
2. Montar o eMMC e voltar o `/boot` guardado:

```bash
sudo mount /dev/mmcblk2p1 /mnt          # confira com lsblk: o eMMC é o de 29 GB sem o cartão
v=6.18.67-current-sunxi64               # a versão que funcionava
sudo rsync -a --delete /mnt/root/boot-$v/ /mnt/boot/
sudo umount /mnt
```

3. Tirar o cartão e ligar. Depois, já com rede, deixar o `apt` coerente: `apt install
   linux-image-current-sunxi64=<versão> linux-dtb-current-sunxi64=<versão> linux-headers-current-sunxi64=<versão>`
   (as versões antigas ficam no repositório: `apt-cache madison linux-image-current-sunxi64`) e `apt-mark hold`
   até a próxima tentativa.
