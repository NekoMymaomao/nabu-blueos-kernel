# minatok20 — BlueOS nabu 内核构建目录

小米平板 5（nabu / SM8150）定制内核的构建脚本与刷机包配置，基于
LineageOS 24.0 sm8150 内核源码（4.14.357-openela）。项目总体说明见
[根目录 README](../README.md)。

## 集成内容

- **SukiSU-Nova**（默认固定提交 `4bec532d`，SUSFS v2.4.0 API 匹配；可用
  `KSU_REF` 覆盖为其他分支/标签/提交）
- **SUSFS v2.4.0**（inline hook）
- **DroidSpaces 前置配置**（KALLSYMS_ALL / KPM / AUDIT 等）
- BORE 调度、MGLRU、BBR/CAKE、F2FS 压缩、KLAPSE 等

## 编译

GitHub Actions 云编译（`.github/workflows/build.yml`，`workflow_dispatch` 触发）：

- Clang：AOSP android17-release `clang-r596125`
- 产物：AnyKernel3 zip `nabu-blueos-ksu-<susfs|nosusfs>-YYYYMMDD-<sha>.zip` 与 `.sha256`

本地编译：

```bash
export CLANG_DIR=/path/to/clang-r596125
bash minatok20/build.sh
bash minatok20/mkdtb.sh out /path/to/mkdtboimg.py
```

## 刷入

OrangeFox / TWRP / LineageOS Recovery 刷 AnyKernel3 zip（`anykernel.sh` 的
`device.name1=nabu`），或解包后 fastboot：

- `boot.img`：保留原 ramdisk，只替换 kernel
- `dtbo.img`：刷 dtbo 分区

刷前备份原 `boot.img` / `dtbo.img`。

## 说明

- 能否开机/root 可用需真机验证。
- SukiSU 驱动在编译时从 GitHub clone 并 checkout 对应提交。
- 许可证：GPL-2.0（见 [`COPYING`](../COPYING)）；AnyKernel3 为 MIT。
