# Kexts & Diagnostic Tools (`kexts-and-tools/`)

本目录存放需要安装到 macOS `/Library/Extensions` 的轻量级图形栈 kext（已针对 Lunar Lake Arc 130V 编译并实机验证）以及用户态测试工具：

## 1. 已包含的文件

| 路径 | 来源 Commit (`lnl-130v`) | 说明 |
|---|---|---|
| `Library/Extensions/IntelXeFB.kext` | `fcc0401` (v4) | Xe2_LPD AUX A (`0x16fa10`) + PICA (`0x16fe04`) EDID、DSC 120/60 Hz LRR、内建 `Color LCD`、HiDPI、零拷贝翻页、10-bit Pipe Gamma |
| `Library/Extensions/NMXAccel.kext` | `9a1dd10` (v2) | Lunar Lake `8086:64a0` 匹配、统一内存 16 GB 显存、硬件翻页与 Gamma |
| `Library/Extensions/NMXAGDC.kext` | `9a1dd10` (v2) | AGDC 桥接与 Pipe Gamma |
| `tools/hpmstat` | `fc22b0b` | `HybridPM` 实时功耗（W）、PL1/PL2、每核 GHz 与 HWP 请求查看器 |
| `tools/list_modes` | `fcc0401` | CoreDisplay / WindowServer 全部分辨率与刷新率枚举工具 |
| `tools/mtl_props` / `mtl_smoke` / `mtl_cube_read` | `9a1dd10` | Metal 3 属性、计算着色器与渲染像素回读验证工具 |

*(注：`IntelXe.kext` (`9a1dd10`) 与 `HybridPM.kext` (`fc22b0b`) 已直接集成在根目录的 `EFI/OC/Kexts/` 中。)*

## 2. 关于完整 `payload.tar`（用户态 Metal / Vulkan 库）

完整安装还需要以下用户态目录（放到 `/Library/GPUBundles/`）：
- `Library/GPUBundles/NVMTLDriverLib.bundle`（内含 `NVMTLDriver` Release `-O2`、`libnvmtl_translate.dylib` 及约 **145 MB** 的 `libLLVM.dylib`）
- `Library/GPUBundles/nvmtl/`（`libvulkan_intel.dylib` Mesa ANV、`intel_icd.json` 等）

因 `libLLVM.dylib` 单文件超过 GitHub 100 MB 限制，不直接放入 Git 历史中。可通过以下任一方式获取：
1. 从驱动仓库 [`yuanshuai2017/intel-gpu-macos-driver`](https://github.com/yuanshuai2017/intel-gpu-macos-driver)（`lnl-130v` 分支）按上游说明编译 `NVMTLDriverLib.bundle` 与 Mesa ANV；
2. 将打包好的 `payload.tar` 作为本仓库的 **GitHub Release 附件**分发，配合 `scripts/install_lnl_ui.sh` 一键安装。
