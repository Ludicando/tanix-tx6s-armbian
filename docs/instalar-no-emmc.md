# Instalar o Armbian no eMMC da TX6s (e fazer backup do Android antes)

Testado em 14/12/2026 (Armbian 26.11, kernel 6.18.67): a caixa rodava do cartão microSD e o sistema foi copiado para o eMMC de 29 GB; depois de tirar o cartão, subiu direto do eMMC (cabo, Wi-Fi, Bluetooth e visor ok). **Isto apaga o Android**: faça o backup primeiro.

## 0. Cuidados

- Confira o alvo antes de qualquer escrita: no Armbian rodando do cartão, o **cartão** é `mmcblk0` e o **eMMC** é `mmcblk2` (confira por `cat /sys/block/mmcblk*/device/type`: `MMC` = eMMC, `SD` = cartão, e pelo tamanho). Mude os comandos se na sua caixa for diferente.
- A ROM do chip tenta o **cartão antes do eMMC**: com o cartão no slot a caixa sempre sobe dele. Isso é a sua rede de segurança (não vira "tijolo") e também o motivo de só dar para provar o boot do eMMC **tirando o cartão**.
- Não aperte o botão de reset (dentro do conector AV): o U-Boot do Android o lê como tecla e abre o recovery (ver [android-original.md](android-original.md)).

## 1. Backup do Android (eMMC inteiro)

Na caixa rodando do cartão, **com o eMMC não montado**:

```
sudo dd if=/dev/mmcblk2 bs=4M status=none | zstd -T0 -3 > mmcblk2-android-emmc.img.zst
sudo dd if=/dev/mmcblk2boot0 bs=1M | zstd > mmcblk2boot0.img.zst     # partições de boot do hardware (podem estar vazias)
sudo dd if=/dev/mmcblk2boot1 bs=1M | zstd > mmcblk2boot1.img.zst
sudo sfdisk -d /dev/mmcblk2 > mmcblk2.sfdisk.txt
```

Calcule o `sha256sum` do eMMC lido na caixa e o do arquivo descomprimido no PC e **confira que são iguais** antes de apagar. Guarde também o `mmcblk2.sfdisk.txt`. Para restaurar: `zstd -dc mmcblk2-android-emmc.img.zst | sudo dd of=/dev/mmcblk2 bs=4M conv=fsync`.

## 2. Gravar o Armbian no eMMC (a partir do sistema rodando do cartão)

Não use `dd` da partição viva (copia o sistema em uso, inconsistente, e duplica o UUID: com cartão e eMMC iguais, `root=UUID=` pode montar o lado errado). Faça sistema de arquivos novo + `rsync`:

```
T=/dev/mmcblk2
sudo wipefs -a ${T}p* ; sudo wipefs -a $T
sudo dd if=/dev/zero of=$T bs=1M count=40 conv=fsync                     # apaga a GPT, o cofre de chaves e o boot_package do Android
printf "label: dos\nunit: sectors\n\n8192,,83\n" | sudo sfdisk --force $T   # MBR (como o cartão): uma partição a partir de 4 MiB
sudo partprobe $T; lsblk $T                                               # confira: só mmcblk2p1
```

A tabela é **MBR (dos)**, não GPT: o SPL da Allwinner fica a 8 KiB, em cima da área da GPT. Copie a lista de recursos do ext4 do cartão (o `mke2fs` do Debian 13 liga `orphan_file`, que o U-Boot pode não ler):

```
sudo mkfs.ext4 -F -L armbi_emmc -m 2 -O ^orphan_file,64bit,metadata_csum,metadata_csum_seed ${T}p1
sudo dumpe2fs -h /dev/mmcblk0p1 | grep features ; sudo dumpe2fs -h ${T}p1 | grep features   # compare
sudo mkdir -p /mnt/src /mnt/emmc
sudo mount ${T}p1 /mnt/emmc
sudo mount --bind / /mnt/src ; sudo mount --make-private /mnt/src        # ver a pegadinha abaixo
sudo rsync -aHAX --numeric-ids /mnt/src/ /mnt/emmc/
```

Troque o UUID antigo pelo novo na **cópia**:

```
NEW=$(sudo blkid -s UUID -o value ${T}p1)
OLD=$(findmnt -no UUID /)
sudo sed -i "s/$OLD/$NEW/g" /mnt/emmc/etc/fstab /mnt/emmc/boot/armbianEnv.txt
sudo grep -rIl $OLD /mnt/emmc/boot /mnt/emmc/etc      # só devem sobrar arquivos .antes-*/.armbian-tuning.*
```

Grave o U-Boot (o mesmo do cartão; o SPL do sunxi serve para SD e eMMC), desmonte e confira:

```
sudo umount /mnt/src /mnt/emmc
sudo bash -c ". /usr/lib/u-boot/platform_install.sh; write_uboot_platform \$DIR /dev/mmcblk2"
cmp <(sudo dd if=/dev/mmcblk0 bs=512 skip=16 count=2048 2>/dev/null) <(sudo dd if=$T bs=512 skip=16 count=2048 2>/dev/null) && echo IDENTICOS
sudo e2fsck -fn ${T}p1
```

Desligue, **tire o microSD** e ligue: deve subir do eMMC (`findmnt /` mostra `mmcblk2p1`). Se não subir, recoloque o cartão.

## Pegadinha: o `rsync` copiou o destino para dentro dele mesmo

O systemd deixa `/` com propagação **compartilhada**. Se você faz `mount --bind / /mnt/src` e **depois** monta o eMMC em `/mnt/emmc`, essa montagem aparece também dentro de `/mnt/src/mnt/emmc`, e o `rsync` copia o destino para dentro de si (cópia aninhada). Use `mount --make-private /mnt/src` logo depois do bind (ou monte o eMMC antes e use `mount --make-rprivate`), e confira a cópia com `rsync -aHAXcn --itemize-changes` (só deve diferir o que você editou de propósito).

## 3. Imagem para reaproveitar (opcional)

Com a partição **desmontada**, `dd` dela para o PC; no PC: `e2fsck -f`, `resize2fs -M`, e monte `[4 MiB iniciais do eMMC (MBR + U-Boot)] + [partição encolhida]`, ajustando o tamanho da partição com `sfdisk`. A imagem inclui senhas de Wi-Fi, chaves de host e o que mais estiver na raiz: guarde-a só em lugar privado/criptografado. Para gravar numa mídia maior depois, aumente a raiz: `parted /dev/X resizepart 1 100%` e `resize2fs /dev/X1`.
