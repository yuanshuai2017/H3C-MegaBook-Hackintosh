# H3C MegaBook 14 (Arc 130V / Core Ultra 5 228V) 性能摸底与瓶颈分析报告

> 基于 2026-12-03 实机采样的 `perf_diag.sh`、`test_hybridpm.sh`、`hpmstat`、内核 `summary.txt` 以及 Windows 11 RAPL 对比数据整理。

---

## 一、实测性能数据汇总

### 1. macOS 桌面帧率与 CPU 频率（`1440×900 HiDPI / 2880×1800`，插电）

| 测试状态 | `WindowServer` 实测频率 | `WindowServer` `%CPU` | 实测翻页帧率 (`flips/s`) | 核显 `act` / `req` MHz |
|---|---:|---:|---:|---:|
| 无 `HybridPM`（拔电 `1680×1050`） | `1.69 GHz` | `123.4%` | `30–31 FPS` | `600–950` / `1850 MHz` |
| 无 `HybridPM`（插电 `1440×900`） | `1.53 GHz` | `100.7%` | `36–40 FPS` | `600–950` / `1850 MHz` |
| **`HybridPM` `epp=128`**（插电 `1440×900`） | `~2.0 GHz` | — | **`51 FPS`** | `850–950` / `933–1383 MHz` |
| **`HybridPM` `epp=0`**（插电 `1440×900`） | **`2.53 GHz`**（P 核峰值 `4.03 GHz`） | **`79.3%`** | **`61 FPS`** | **`600`** / `1850 MHz` |

- **Pipe A 硬件 VBlank**：实测每 10 秒稳定触发 ~1,200 次 display IRQ，**精确 120.0 Hz**。
- **GPU 单任务渲染耗时**（`debug.intelxe.jobtime=1` + `fw_hold=1`）：即使核显在半速下，`exec->guc = 14–20 us`、`batch = 3.0–3.7 ms`（低于 120 Hz 的 `8.33 ms` 帧预算）。
- **Metal 进程冷启动**：`mtl_smoke` 实测 `0.24 s`（含加载 `NVMTLDriver` + `libLLVM` + `libvulkan_intel`）。

### 2. macOS vs Windows 11 实时功耗对比（插电）

| 指标 | Windows 11 轻载桌面（平衡模式） | macOS 待机（`HybridPM` + `idlehalt=0`） | macOS 拖窗口（`HybridPM`） |
|---|---:|---:|---:|
| **整包 `PKG`** | `6.6 – 7.6 W` | `4.1 W` | `9.0 – 10.3 W`（`MSR PL1 = 12.0 W`） |
| **CPU `IA / PP0`** | `2.0 – 2.6 W` | `0.2 W` | `1.5 – 2.4 W` |
| **核显 `GT / PP1`** | `0.05 – 0.17 W` | `0.0 W` | `1.1 – 1.3 W` |
| **内存 `DRAM`** | `0.25 W` | — | — |
| **温度 / 限频位** | 后台跑 `dptftcs` + `ipfsvc` 动态提墙 | `51 °C`, `limits: OTHER` | `55 °C`, `limits: OTHER` |

---

## 二、为什么目前仍卡在 ~61 FPS 且 Safari 偏卡？（三大实锤原因）

1. **统一内存上禁用了 `surfvram` 跨进程零拷贝（Safari 卡顿与 TLB 毛刺头号元凶）**
   - `nullmoth/plugin/nvmtl_vk.c:2731` 硬编码 `if (!g_dev || g_integrated) return 0;`，`kernel/IntelXe/xe_core.cpp:9498` 的 `xeSurfAdopt` 只支持独显 VRAM。
   - 导致 Safari / App 每渲染一帧都要走 **`surface-out`（`MAP_USERPTR` + GPU 拷贝 + `VM_UNBIND` + TLB 刷新）+ WindowServer `surface-in`（再一次 `MAP_USERPTR` + GPU 拷贝 + `VM_UNBIND` + TLB 刷新）**。
   - 日志实锤：5 分钟内产生 **`3,885` 次 TLB 刷新（最大单次卡顿 `244.6 ms`）**、**`3,806` 次 unbind**。

2. **M4（Flat CCS 硬件无损压缩）尚未启用**
   - `nullmoth/plugin/nvmtl_vk.c:1462` 目前在 M4 系统 BO CCS 清零实现前主动避开了 Xe2 压缩 memory type；
   - 导致所有 2.8K/3.3K 渲染目标与 Tahoe 液态玻璃模糊全程未压缩读写 LPDDR5X，带宽开销偏高 40%–60%。

3. **Arc 130V 在 `req = 1850 MHz` 时实际频率 `act` 反常锁死在 `600 MHz` + `MSR PL1 = 12.0 W`**
   - 当 `req <= 950 MHz` 时 `act` 1:1 跟踪，一旦 `req = 1850 MHz` 反而掉到 `600 MHz`（整包才 9 W、55 °C）；
   - `MSR 0x610` 显示 `PL1 = 12.0 W, PL2 = 25.0 W`（未锁定），`MCHBAR PL1 = 0.0 W (off)`，`limits now: OTHER` 常亮；需读取 **`GT_PERF_LIMIT_REASONS (0x1381a8)`** + 纯 GPU 满载测试进一步定案。

---

## 三、已排除的误区

- **`idlehalt=0` 不是功耗元凶**：`hpmstat` 实测待机 `IA = 0.2 W`、`busy% = 0%`，且去掉会导致 LNL 开机卡死，必须保留。
- **不要切 `NVMTL_DESC_MODEL=buffer`**：上游 `docs/design/DESIGN-anv-descbuf-cost.md` 实测 Xe2 上 `buffer` 模型反而慢 3 倍，保持 `classic`。
- **不要折腾 `tlb_inring=1`**：上游 `docs/design/DESIGN-rb8-cost.md` 证实无收益；解决 TLB 卡顿的正解是打通统一内存 `surfvram` 消灭无谓的 `MAP_USERPTR/UNBIND`。
