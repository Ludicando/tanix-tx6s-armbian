# O Android original da TX6s: mapa do eMMC, botão de reset e DRM

Lido do backup completo do eMMC e do Android rodando por ADB, em 14/12/2026, numa TX6s (H616, 4 GB, AXP305, Android 10 build `eng...userdebug test-keys`, kernel 4.9.170). Nomes de partição e offsets abaixo valem para este firmware; confira o seu com `sfdisk -d` no backup.

## Mapa do eMMC (29 GB)

| Onde | O que é |
|---|---|
| 8 KiB (setor 16) | `boot0` `eGON.BT0` (1ª etapa, lida pela ROM do chip) |
| 6 MiB | **cofre de chaves cru** (texto: chaves `usid` e `mac`) |
| 16 MiB (~1,25 MiB) | `sunxi-package` (U-Boot, ATF, SCP, DTB do Android) |
| GPT, 17 partições | `bootloader` 32M (vfat), `env` 16M, `boot` 32M, `super` 2G, `misc`, `recovery` 32M, `cache` 1G, `vbmeta*`, `metadata`, `private` 16M, `frp`, `empty`, `media_data`, `Reserve0`, `UDISK` (resto, dados) |
| `mmcblk*boot0/1` | 4 MiB cada, vazias |

A imagem do Armbian no eMMC (partição a partir de 4 MiB) **sobrescreve** tudo isso, inclusive o cofre de chaves (por isso o MAC de fábrica deve ser guardado antes, ver [descoberta.md](descoberta.md)).

## O botão de reset

O botão escondido no conector AV é lido pelo U-Boot do Android como uma **tecla** (leitura do `env`): `recovery_key_value_min/max = 0x10/0x13` → `boot_recovery` (carrega a partição `recovery`: a tela do Android com "update from SD"); `fastboot_key_value_min/max = 0x2/0x8` → `fastboot`; sem tecla → `boot_normal` (`sunxi_flash read 45000000 boot; bootm`). Com o botão apertado a caixa foi ao eMMC e ignorou o cartão. **Depois do Armbian no eMMC essa lógica some** (o U-Boot do Android e a partição `recovery` são sobrescritos). A ROM do chip tenta o **cartão SD antes do eMMC**, então um cartão com Linux (sem apertar o botão) é a recuperação; não há "tijolo" por software.

## DRM (Widevine/HDCP): não há o que preservar

- O `env` só traz `keybox_list=hdcpkey,widevine` (os **nomes** esperados). A partição `private` (onde caixas comuns guardam as chaves) está **100% vazia** nesta unidade, assim como `misc` e `media_data`; `metadata` só tem estrutura do Android.
- Há OP-TEE (`tee_supplicant`, 2 TAs em `/vendor/lib/optee_armtz`) e o HAL `android.hardware.drm@1.2-service-lazy.widevine`, mas o app de código aberto *Kaltura Device Info* (F-Droid, `com.oF2pks.kalturadeviceinfos`) mostra `widevine → MediaDrm: "Unsupported init"` e `playready → "Unsupported init"`; só o ClearKey inicializa. Ou seja, nem L1 nem L3 neste firmware.
- Mesmo com chaves, no Linux nada as usaria: Widevine L1 depende do ambiente seguro e do pipeline de vídeo protegido do Android; navegadores Linux só usam L3 por software.

Conclusão: gravar o Armbian no eMMC não perde nenhuma chave de DRM (nesta unidade). Em outra revisão com `private` preenchida, o backup acima as guarda.
