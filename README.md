# BlueOS nabu 内核 · SukiSU-Nova + SUSFS + DroidSpaces

小米平板 5（nabu / SM8150）定制内核，基于 LineageOS 24.0 内核源码（4.14.357-openela）。
从 davinci（同为 4.14.357-openela 的 SM6150 设备）已调通实现移植，两者同出 LOS sm8150 内核仓库。

## 集成内容
- **SukiSU-Nova**（`builtin` 分支，配套 SUSFS v2.4.0 的 builtin-old 风格）：root + KPM
- **SUSFS v2.4.0**：root 隐藏（sus_path / spoof_uname / hide_symbols / sus_kstat / sus_map / open_redirect）
- **DroidSpaces 前置**：KALLSYMS_ALL / KPM / AUDIT 等容器依赖配置
- **内核特性**：BORE 调度、MGLRU、BBR/CAKE 网络、F2FS 压缩、KLAPSE、LKGR 等
- 已移除 davinci 专属的 CPU 调频/触摸参数（nabu 是 SM8150，cluster 布局不同）

## 编译
GitHub Actions 云编译（`workflow_dispatch` 触发）：
- Clang：AOSP android17-release clang-r596125
- 产物：AnyKernel3 zip（`nabu-blueos-ksu-*.zip`）+ sha256

本地编译：
```bash
export CLANG_DIR=/path/to/clang-r596125
bash minatok20/build.sh
bash minatok20/mkdtb.sh out /path/to/mkdtboimg.py
```

## 刷入
OrangeFox / TWRP / LineageOS Recovery 刷 AK3 zip；或解包后 fastboot：
- `boot.img`：AK3 的 `split_boot; flash_boot` 保留 ramdisk 只换 kernel
- `dtbo.img`：刷 dtbo 分区

刷前备份原 boot.img / dtbo.img。

## 已知边界
- hook 调用点、SUSFS 源码、配置断言均已随树固化；能否开机/root 可用需真机验证
- SukiSU 驱动在编译时从 GitHub 镜像 clone `builtin` 分支
