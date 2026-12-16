# Realtek RTD1325 boot images

The vendor LK loads Android-style boot images. It does not run U-Boot or
extlinux. The verified layout on this board (eMMC GPT, AVB disabled) is:

| partition | header | contents |
| :-- | :-- | :-- |
| `boot_a` (47 MiB) | boot v4 | gzip-compressed arm64 `Image` (no ramdisk) |
| `vendor_boot_a` (32 MiB) | vendor boot v4 | DTB (`dtb_offset 0x3000000`) + bootconfig + empty legacy-LZ4 vendor ramdisk |
| `init_boot_a` (4 MiB) | boot v4 | legacy-LZ4 initramfs that mounts the root partition and switch_roots |
| `userdata` (GPT p59) | - | ext4 root filesystem |

All initrd streams must use the **legacy** LZ4 frame format (`lz4 -l`); the
kernel's `unlz4` decoder concatenates the vendor ramdisk and the `init_boot`
ramdisk as one legacy-LZ4 stream. Any other compression (gzip, normal lz4)
breaks initramfs unpacking.

`mkboot-images.sh` packs the kernel, DTB, initrd and rootfs produced by an
Armbian build into the images above. It needs `mkbootimg` (header v4, for
example AOSP `system/tools/mkbootimg/mkbootimg.py`), `lz4` and `dtc`.

Fastboot / LK console flashing addresses used during bring-up:

- `boot_a`: LBA 112072, 47,185,920 bytes
- `vendor_boot_a`: LBA 296392, 33,554,432 bytes
- `init_boot_a`: LBA 95688, 4,194,304 bytes
- `userdata`: `/dev/mmcblk0p59`

Kernel command line: `earlycon=uart8250,mmio32,0x98007800
console=ttyS0,460800 8250.nr_uarts=3 loglevel=7 panic=10`, plus whatever the
LK adds (`root=`, `bootconfig`, `initrd=0x9000000,<size>`).
