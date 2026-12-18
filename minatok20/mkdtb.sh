#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
#
# Build dtb (for boot.img, header v2) and dtbo.img the same way
# LineageOS does for sm6150-common (no BOARD_DTB_CFG / BOARD_DTBO_CFG):
#   dtb      = all built *.dtb, sorted, concatenated
#   dtbo.img = mkdtboimg create --page_size=4096 <all built *.dtbo, sorted>
#
# Usage: mkdtb.sh <kernel out dir> <path to mkdtboimg.py>

set -euo pipefail

OUT="$(cd "$1" && pwd)"
MKDTBOIMG="$2"
DTS="$OUT/arch/arm64/boot/dts"
DEST="$OUT/minatok20"

mkdir -p "$DEST"

# Explicit, sorted lists matching the LineageOS sm8150-common build for nabu:
#  - dtb  (appended to boot): the 4 base sm8150-xiaomi dtbs
#  - dtbo (dtbo.img): the xiaomi sm8150 overlays (nabu included)
DTBS=(
	"$DTS/qcom/sm8150-v2-xiaomi.dtb"
	"$DTS/qcom/sm8150-xiaomi.dtb"
	"$DTS/qcom/sm8150p-v2-xiaomi.dtb"
	"$DTS/qcom/sm8150p-xiaomi.dtb"
)
DTBOS=(
	"$DTS/qcom/andromeda-sm8150-overlay.dtbo"
	"$DTS/qcom/andromeda-sm8150-p1-overlay.dtbo"
	"$DTS/qcom/andromeda-sm8150-p1_1-overlay.dtbo"
	"$DTS/qcom/andromeda-sm8150-p2-overlay.dtbo"
	"$DTS/qcom/andromeda-sm8150-p2_1-overlay.dtbo"
	"$DTS/qcom/andromeda-sm8150-p2_2-overlay.dtbo"
	"$DTS/qcom/andromeda-sm8150-p2_21-overlay.dtbo"
	"$DTS/qcom/andromeda-sm8150-p2_22-overlay.dtbo"
	"$DTS/qcom/cepheus-sm8150-overlay.dtbo"
	"$DTS/qcom/crux-sm8150-overlay.dtbo"
	"$DTS/qcom/nabu-sm8150-overlay.dtbo"
	"$DTS/qcom/raphael-sm8150-overlay.dtbo"
	"$DTS/qcom/vayu-sm8150-overlay.dtbo"
)
for f in "${DTBS[@]}" "${DTBOS[@]}"; do
	[ -f "$f" ] || { echo "missing expected dtb/dtbo: $f"; exit 1; }
done

echo "== dtb (${#DTBS[@]} files):"
printf '   %s\n' "${DTBS[@]#$DTS/}"
cat "${DTBS[@]}" > "$DEST/dtb"

echo "== dtbo (${#DTBOS[@]} files):"
printf '   %s\n' "${DTBOS[@]#$DTS/}"
python3 "$MKDTBOIMG" create "$DEST/dtbo.img" --page_size=4096 "${DTBOS[@]}"

ls -l "$DEST"
