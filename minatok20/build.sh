#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
#
# SukiSU-Nova + SUSFS + DroidSpaces kernel for Xiaomi Pad 5 (nabu)
# Used by both GitHub Actions and local builds.
#
# Environment variables:
#   CLANG_DIR   Path to an AOSP clang prebuilt (required)
#   OUT         Output directory (default: ./out)
#   KSU         true/false  Integrate SukiSU-Nova (default: true)
#   KSU_REF     SukiSU-Nova branch/tag/commit (default: builtin)
#   SUSFS       true/false  Use SUSFS inline hook; false = KSU manual hook (default: true)
#   JOBS        Parallel jobs (default: nproc)
#   USE_CCACHE  true/false (default: true if ccache is installed)

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

: "${CLANG_DIR:?CLANG_DIR must point to an AOSP clang prebuilt}"
OUT="${OUT:-$ROOT/out}"
KSU="${KSU:-true}"
KSU_REF="${KSU_REF:-builtin}"
SUSFS="${SUSFS:-true}"
JOBS="${JOBS:-$(nproc)}"
if [ -z "${USE_CCACHE:-}" ]; then
	command -v ccache >/dev/null && USE_CCACHE=true || USE_CCACHE=false
fi

export PATH="$CLANG_DIR/bin:$PATH"
export KBUILD_BUILD_USER="nabu-ksu"
export KBUILD_BUILD_HOST="github-actions"

# Overlay DTBs use top-level &label nodes, which the in-tree dtc 1.4.4 cannot
# parse (LineageOS builds with the host dtc via DTC_EXT). Prefer a system dtc.
if [ -z "${DTC_EXT:-}" ] && command -v dtc >/dev/null 2>&1; then
	DTC_EXT="$(command -v dtc)"
fi
echo "== DTC_EXT=${DTC_EXT:-<in-tree>} $( [ -n "${DTC_EXT:-}" ] && dtc --version | head -n1 )"

echo "== clang: $(clang --version | head -n1)"
echo "== KSU=$KSU KSU_REF=$KSU_REF SUSFS=$SUSFS JOBS=$JOBS CCACHE=$USE_CCACHE"

# Fixed version suffix (avoids "-dirty" from KernelSU setup touching drivers/)
echo "-g$(git rev-parse --short=12 HEAD)" > .scmversion

# ---------------------------------------------------------------------------
# SukiSU-Nova: upstream Forgejo builtin (with GitHub fallback)
# ---------------------------------------------------------------------------
if [ "$KSU" = "true" ]; then
	# Pin to the exact GitHub commit whose SUSFS API matches in-tree susfs.c v2.4.0.
	# (Forgejo "builtin" = 5803ed42 uses the OLD susfs API -> build breaks.)
	KSU_GITHUB_URL="https://github.com/SukiSU-Nova/SukiSU-Nova.git"
	# Default ("builtin" or empty) maps to the pinned GitHub commit whose SUSFS API
	# matches in-tree susfs.c v2.4.0; any explicit ref is checked out as given.
	KSU_PIN="4bec532dd447e2852aa8932afa768255350c103a"
	if [ -z "${KSU_REF:-}" ] || [ "$KSU_REF" = "builtin" ]; then
		KSU_REF="$KSU_PIN"
	fi
	if [ ! -d KernelSU/.git ]; then
		rm -rf KernelSU
		git clone "$KSU_GITHUB_URL" KernelSU
	fi
	git -C KernelSU checkout -q "$KSU_REF"
	echo "== SukiSU-Nova ref: $KSU_REF @ $(git -C KernelSU rev-parse HEAD)"
	ln -sfn "../KernelSU/kernel" drivers/kernelsu
	grep -q "kernelsu" drivers/Makefile || printf "\nobj-\$(CONFIG_KSU) += kernelsu/\n" >> drivers/Makefile
	grep -q 'source "drivers/kernelsu/Kconfig"' drivers/Kconfig || sed -i '/endmenu/i\source "drivers/kernelsu/Kconfig"' drivers/Kconfig

	# Patch SukiSU-Nova (builtin-old) for Linux 4.14 non-GKI + KPM compatibility:
	# 1. <linux/static_call.h> only exists on 5.10+ (and is unused in KernelSU)
	[ -f KernelSU/kernel/kernel_includes.h ] && sed -i '/#include <linux\/static_call.h>/d' KernelSU/kernel/kernel_includes.h
	# 2. Linux 4.14 access_ok() takes 3 args (type, addr, size); kpm.c uses the 2-arg form.
	#    ksu_access_ok() in kernel_compat.h maps to the 3-arg form on <5.x (VERIFY_READ is defined).
	[ -f KernelSU/kernel/extension/kpm/kpm.c ] && sed -i 's/!access_ok(/!ksu_access_ok(/g' KernelSU/kernel/extension/kpm/kpm.c
	# 3. Qualcomm 4.14 backported task_struct->thread_pid from 4.19 (replacing pids[PIDTYPE_PID])
	[ -f KernelSU/kernel/extension/kpm/super_access.c ] && sed -i 's/LINUX_VERSION_CODE < KERNEL_VERSION(4, 19, 0)/LINUX_VERSION_CODE < KERNEL_VERSION(4, 14, 0)/g' KernelSU/kernel/extension/kpm/super_access.c
	# 4. Silence all KernelSU dmesg output unless CONFIG_KSU_DEBUG is enabled (stealth / KSU_NOPRINTK)
	cat > KernelSU/kernel/include/klog.h <<'EOF'
#ifndef __KSU_H_KLOG
#define __KSU_H_KLOG

#include <linux/printk.h>

#ifdef pr_fmt
#undef pr_fmt
#define pr_fmt(fmt) "KernelSU: " fmt
#endif

#ifndef CONFIG_KSU_DEBUG
#undef pr_info
#define pr_info(fmt, ...) no_printk(KERN_INFO pr_fmt(fmt), ##__VA_ARGS__)
#undef pr_notice
#define pr_notice(fmt, ...) no_printk(KERN_NOTICE pr_fmt(fmt), ##__VA_ARGS__)
#undef pr_warn
#define pr_warn(fmt, ...) no_printk(KERN_WARNING pr_fmt(fmt), ##__VA_ARGS__)
#undef pr_warn_once
#define pr_warn_once(fmt, ...) no_printk(KERN_WARNING pr_fmt(fmt), ##__VA_ARGS__)
#undef pr_alert
#define pr_alert(fmt, ...) no_printk(KERN_ALERT pr_fmt(fmt), ##__VA_ARGS__)
#undef pr_err
#define pr_err(fmt, ...) no_printk(KERN_ERR pr_fmt(fmt), ##__VA_ARGS__)
#endif

#endif
EOF
fi

# ---------------------------------------------------------------------------
# Toolchain flags (same style as LineageOS: LLVM=1 LLVM_IAS=1)
# ---------------------------------------------------------------------------
CC_BIN="clang"
[ "$USE_CCACHE" = "true" ] && CC_BIN="ccache clang"

MAKE_ARGS=(
	-C "$ROOT"
	O="$OUT"
	ARCH=arm64
	LLVM=1
	LLVM_IAS=1
	CC="$CC_BIN"
	LD=ld.lld
	AR=llvm-ar
	NM=llvm-nm
	OBJCOPY=llvm-objcopy
	OBJDUMP=llvm-objdump
	READELF=llvm-readelf
	STRIP=llvm-strip
	HOSTCC=clang
	HOSTCXX=clang++
	CROSS_COMPILE=aarch64-linux-gnu-
	CROSS_COMPILE_ARM32=arm-linux-gnueabi-
	CROSS_COMPILE_COMPAT=arm-linux-gnueabi-
	CLANG_TRIPLE=aarch64-linux-gnu-
	KCFLAGS="-Wno-error=implicit-enum-enum-cast -Wno-error=implicit-function-declaration"
)

[ -n "${DTC_EXT:-}" ] && MAKE_ARGS+=(DTC_EXT="$DTC_EXT")

mkdir -p "$OUT"
DEFCONFIGS="vendor/sm8150-perf_defconfig vendor/xiaomi/sm8150-common.config vendor/xiaomi/nabu.config vendor/minatok20.config vendor/minatok20_stage2.config vendor/minatok20_stage3.config"
# The SUSFS feature flags live in a fragment so the exact feature set is
# pinned (and sus_kstat/sus_map/open_redirect/sus_mount stay off on 4.14).
if [ "$KSU" = "true" ] && [ "$SUSFS" = "true" ]; then
	DEFCONFIGS="$DEFCONFIGS vendor/minatok20_susfs.config"
fi
make "${MAKE_ARGS[@]}" $DEFCONFIGS

CFG="$ROOT/scripts/config --file $OUT/.config"
if [ "$KSU" = "true" ]; then
	$CFG -e KSU -e KPM -e KSU_FEATURE_ADBROOT
	$CFG -e DRM_MSM_KCAL_CTRL
	if [ "$SUSFS" = "true" ]; then
		$CFG -e KSU_SUSFS -e KSU_SUSFS_PRIORITY_UID_FILTER
	else
		$CFG -d KSU_SUSFS
	fi
else
	$CFG -d KSU
fi
make "${MAKE_ARGS[@]}" olddefconfig

# Verify the selected options survived olddefconfig
if [ "$KSU" = "true" ]; then
	grep -q '^CONFIG_KSU=y' "$OUT/.config" || { echo "CONFIG_KSU not enabled"; exit 1; }
	grep -q '^CONFIG_KPM=y' "$OUT/.config" || { echo "CONFIG_KPM not enabled"; exit 1; }
	if [ "$SUSFS" = "true" ]; then
		grep -q '^CONFIG_KSU_SUSFS=y' "$OUT/.config" || { echo "CONFIG_KSU_SUSFS not enabled"; exit 1; }
		grep -q '^CONFIG_KSU_SUSFS_PRIORITY_UID_FILTER=y' "$OUT/.config" || { echo "CONFIG_KSU_SUSFS_PRIORITY_UID_FILTER not enabled"; exit 1; }
	else
		if grep -q '^CONFIG_KSU_SUSFS=y' "$OUT/.config"; then
			echo "CONFIG_KSU_SUSFS should be disabled when SUSFS=false"; exit 1
		fi
	fi
fi
for opt in AUDIT KALLSYMS KALLSYMS_ALL LTO_CLANG THINLTO F2FS_FS_COMPRESSION KLAPSE LRU_GEN LRU_GEN_ENABLED USB_CONFIGFS_F_HID NETFILTER_XT_TARGET_HL CRYPTO_ZSTD CRYPTO_LZ4HC ZRAM_MULTI_COMP TCP_CONG_BBR TCP_CONG_BBR2 NET_SCH_CAKE SCHED_BORE; do
	grep -q "^CONFIG_${opt}=y" "$OUT/.config" || { echo "CONFIG_${opt} must stay enabled"; exit 1; }
done
if grep -q '^CONFIG_ZRAM_WRITEBACK=y' "$OUT/.config"; then
	echo "CONFIG_ZRAM_WRITEBACK must stay disabled"; exit 1
fi
# The AnyKernel3 package ships no .ko files (do.modules=0), so the kernel must
# not build anything as a module.
if grep -q '=m$' "$OUT/.config"; then
	echo "ERROR: kernel config still has modules (=m); make them built-in or disable:"
	grep '=m$' "$OUT/.config"
	exit 1
fi

make "${MAKE_ARGS[@]}" -j"$JOBS"

KERNEL_IMG="$OUT/arch/arm64/boot/Image"
[ -f "$KERNEL_IMG.gz" ] && KERNEL_IMG="$KERNEL_IMG.gz"
ls -l "$KERNEL_IMG"
echo "== Kernel release: $(cat "$OUT/include/config/kernel.release")"
