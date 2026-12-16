#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
#
# Pack Armbian kernel/DTB/initrd outputs into the Android-style boot images
# used by the Realtek RTD1325 vendor LK (RTD1325 EVB).
#
# Usage:
#   mkboot-images.sh --kernel Image --dtb rtd1325-evb.dtb \
#                    --initrd initrd.img --cmdline "root=..." --outdir out/
#
# Requires: mkbootimg (header v4, e.g. AOSP system/tools/mkbootimg/mkbootimg.py),
#           lz4, gzip, cpio, zstd/xz/gzip (for decompressing the Armbian initrd).
set -euo pipefail

BOOT_PART_SIZE=47185920                     # boot_a GPT partition (45 MiB)
VENDOR_BOOT_PART_SIZE=$((32 * 1024 * 1024))   # vendor_boot_a (33554432 B)
INIT_BOOT_PART_SIZE=$((4 * 1024 * 1024))      # init_boot_a (4194304 B)
BOOTCONFIG_FILE="$(dirname "$0")/bootconfig"

KERNEL="" DTB="" INITRD="" CMDLINE="" OUTDIR="."
while [[ $# -gt 0 ]]; do
	case "$1" in
		--kernel) KERNEL="$2"; shift 2 ;;
		--dtb) DTB="$2"; shift 2 ;;
		--initrd) INITRD="$2"; shift 2 ;;
		--cmdline) CMDLINE="$2"; shift 2 ;;
		--bootconfig) BOOTCONFIG_FILE="$2"; shift 2 ;;
		--outdir) OUTDIR="$2"; shift 2 ;;
		*) echo "unknown argument: $1" >&2; exit 1 ;;
	esac
done

for f in "$KERNEL" "$DTB" "$INITRD" "$BOOTCONFIG_FILE"; do
	[[ -f "$f" ]] || { echo "missing input: $f" >&2; exit 1; }
done
command -v mkbootimg >/dev/null || { echo "mkbootimg not found" >&2; exit 1; }
mkdir -p "$OUTDIR"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

# 1. boot_a: gzip kernel only (no ramdisk).
gzip -9 -c "$KERNEL" > "$TMP/Image.gz"
mkbootimg --header_version 4 ${CMDLINE:+--cmdline "$CMDLINE"} \
	--kernel "$TMP/Image.gz" --output "$TMP/boot_a.img"

# 2. init_boot_a: Armbian initrd recompressed into a legacy-LZ4 cpio (lz4 -l).
magic=$(head -c 4 "$INITRD" | od -An -tx1 | tr -d ' \n')
case "$magic" in
	02214c18) cp "$INITRD" "$TMP/initrd.cpio.lz4" ;;
	1f8b*)    gzip -dc "$INITRD" | lz4 -l -9 -c > "$TMP/initrd.cpio.lz4" ;;
	28b52ffd) zstd -dc "$INITRD" | lz4 -l -9 -c > "$TMP/initrd.cpio.lz4" ;;
	fd377a58) xz -dc "$INITRD" | lz4 -l -9 -c > "$TMP/initrd.cpio.lz4" ;;
	*)        lz4 -l -9 -c < "$INITRD" > "$TMP/initrd.cpio.lz4" ;;
esac
mkbootimg --header_version 4 \
	--ramdisk "$TMP/initrd.cpio.lz4" --output "$TMP/init_boot.img"

# 3. vendor_boot_a: DTB + bootconfig + empty legacy-LZ4 vendor ramdisk.
mkdir -p "$TMP/vempty/placeholder"
(cd "$TMP/vempty" && find . -print | cpio -o -H newc --quiet) | lz4 -l -9 -c > "$TMP/vendor_ramdisk.lz4"
mkbootimg --header_version 4 --pagesize 2048 --base 0 \
	--kernel_offset 0x31008000 --ramdisk_offset 0x09000000 --tags_offset 0x100 \
	--dtb_offset 0x3000000 --board '' --vendor_cmdline 'bootconfig bootconfig' \
	--dtb "$DTB" --vendor_bootconfig "$BOOTCONFIG_FILE" \
	--vendor_ramdisk "$TMP/vendor_ramdisk.lz4" --vendor_boot "$TMP/vendor_boot.img"

pad() { # pad <in> <out> <size>
	cp "$1" "$2"
	truncate -s "$3" "$2"
}
pad "$TMP/boot_a.img"        "$OUTDIR/boot_a.img"        "$BOOT_PART_SIZE"
pad "$TMP/vendor_boot.img"   "$OUTDIR/vendor_boot_a.img" "$VENDOR_BOOT_PART_SIZE"
pad "$TMP/init_boot.img"     "$OUTDIR/init_boot_a.img"   "$INIT_BOOT_PART_SIZE"
echo "Wrote $OUTDIR/{boot_a,vendor_boot_a,init_boot_a}.img"
