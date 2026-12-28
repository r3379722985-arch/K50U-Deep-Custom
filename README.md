# K50U 深度定制

> 一套为 **Redmi K50 Ultra (`diting`) · HyperOS** 打造的开源一体式深度定制套件（KernelSU / APatch / Magisk 模块）。
> 将 **纯 C11 事件驱动控充与 PI 恒温闭环**、**4GB LZ4 ZRAM 安全收敛**、**VM & UFS 3.1 调优**、**HyperOS `logd` 26 项精准降噪**、**零常驻二段式 Doze 白名单治理**、**AppleInputForSogou 开机一次性同步**、**全局 120Hz / 果味美学** 全部收束进一个毛玻璃 WebUI，并附带 **HyperLight「清透水晶」液态玻璃预设** 与 **完整生态复刻指南**。
>
> **100% 本地离线运行 · 默认零侵入 · 全开关可无损还原 · GitHub Actions 全自动编译与回归审计**

![version](https://img.shields.io/badge/version-v4.1.1-blue)
![platform](https://img.shields.io/badge/platform-KernelSU%20%7C%20APatch%20%7C%20Magisk-green)
![device](https://img.shields.io/badge/device-Redmi%20K50%20Ultra%20(diting)-orange)
![license](https://img.shields.io/badge/license-MIT-lightgrey)

---

## 一、为什么做这个整合版？

此前 K50U 的深度调校往往分散在五六个独立模块和零散脚本里（控充工具箱、独立 ZRAM 模块、`service.d` Doze 清理脚本、开机自愈任务、`logd` 降噪、视觉预设……），刷机换包后极难复现，还容易互相打架。

**「K50U 深度定制 v4.1.1」** 将所有经过长期主力机实测验证的优化**统一收束为单一可刷入模块 + 配套预设仓库**：

```mermaid
flowchart LR
  UI["毛玻璃 WebUI / CLI"] --> TB["scripts/toolbox.sh"]
  TB --> CHG["C11 控充恒温守护 k50u_chgd<br/>(Netlink+inotify 拔线 0 轮询)"]
  TB --> OPT["scripts/deep_opt.sh<br/>(ZRAM / VM+UFS / 26-Tag logd / 二段 Doze / 输入法同步)"]
  TB --> SYS["系统净化与果味美学<br/>(Hosts / 遥测 / 120Hz / 音效动画)"]
  PRE["presets/ 配套预设包"] --> HL["HyperLight 清透水晶 51 项 JSON"]
  PRE --> FR["Frosty 零冲突精简 3 开关"]
  PRE --> LG["联动 HyperOS-iOS26-LiquidGlass & HyperIsland-iOS"]
```

---

## 二、核心特性一览

### 1. 纯 C11 事件驱动控充与 PI 恒温引擎 (`native/k50u_chgd.c`)
- **拔线 0 轮询**：单进程 `poll()` 监听 `NETLINK_KOBJECT_UEVENT` + `inotify` + `signalfd`，未插线时无限阻塞待机，零定时唤醒。
- **整数 PI + 温升斜率前馈锁温**：支持 36 / 37 / 38 / 39℃ 目标温度动态控流，含防饱和积分与原厂温控自动让行。
- **物理插线多后端控充**：支持 70 / 80 / 85 / 90% 充电上限、硬件旁路 / 夜间停充 / 输入断充自动择优、前台游戏自动旁路、定时睡眠慢充（含 POSIX `TZ` 导出，避免 musl 静态二进制按 UTC 误判）、出门临时充满（拔线自动复位）、42℃ 紧急停充与 ≤15% 防关机红线。
- **无缝回退**：若二进制缺失，自动无缝降级为纯 Shell 守护。

### 2. ZRAM 智能收敛与 VM / UFS 3.1 调优 (`scripts/deep_opt.sh`)
- **三档可选**：`随系统`（默认零侵入）/ **`4GB LZ4`（主力推荐）** / `0 ZRAM 纯物理`。
- **防 OOM 安全校验**：在执行 `swapoff` 重设 ZRAM 前强制校验 `MemAvailable > swapUsed + 512 MB`，内存紧张时自动跳过防杀后台。
- **VM & UFS 3.1 调优**：`swappiness=10`、`page-cluster=0`、`vfs_cache_pressure=80`、`watermark_scale_factor=30`、`min_free_kbytes=32768`、`dirty_ratio=15/5`，并动态遍历 UFS 块设备将 `read_ahead_kb` 收敛至 `128 KB`，降低小文件随机读放大。

### 3. HyperOS `logd` 29 项刷屏精准降噪
- 停用 `persist.logd.logpersistd.enable`，精准压制 29 个 HyperOS 与高通平台高频刷屏日志 Tag（含 `SurfaceFlinger`、`HWUI`、`backgroundBlur`、`InputMethodService`、`SchedBoost*`、`GreezeManager`、`AurogonFilterManager`、`hyos_spawner`、`OomAdjuster` 等）。
- **只降噪、不盲杀**：完整保留崩溃与致命错误日志，且不受 Frosty 避让限制，独立生效。

### 4. 零常驻二段式 Doze 治理 & 输入法开机同步
- **0 后台常驻进程（二段式 Doze 清理）**：开机后派生一次性子任务，等待 `sys.boot_completed=1` → 等待 CE 加密存储解锁 → **25 秒与 90 秒两轮补刀**（压制 MIUI PowerKeeper 开机晚回写）将名单内已安装应用移出 `deviceidle whitelist` 并设为 `restricted` 待机桶，随即干净退出。
- **AppleInputForSogou 开机一次性同步（按需触发）**：若已安装 `com.chiron.iosemoji`，开机解锁且搜狗进程就绪后一次性广播 `chiron_config.xml` 配置键值，解决 Android 17 包可见性隔离导致的冷启动默认态回退；未安装该模块时零操作零开销。
- WebUI 内支持**可视化勾选 Doze 治理名单**与随时一键补刀清理 / 手动触发输入法同步。

### 5. 深层省电、显示手感与果味美学
- 关闭 MIUI 广告遥测组件、`upload_log_pref` 日志上传以及 Wi-Fi/BLE 常驻后台扫描；内置 Systemless 轻量去广告 Hosts（自动避让 `YH_hosts`）。
- 锁定全局 120Hz（同步写入 `system/secure user_refresh_rate`、`secure miui_refresh_rate`、`min/peak_refresh_rate` 与 `is_smart_fps=0`）、`0.75x` 过渡动画阻尼、全机无损震动快照控制、TCP 低延迟调优。
- 可选白苹果进度条开机动画（非 `diting` 机型自动关闭防拉伸）、18 组 iOS 拟真系统音效（支持 WebUI 原声试听与小米充电音修复）、外挂 Emoji 与自定义音源槽位。
- 内置 4 套一键场景档案：**💎 深度定制（主力推荐）** / 🌿 日常均衡 / 🔋 极致省电 / 🎮 游戏控充。

### 6. 配套视觉与生态预设 (`presets/` & `docs/`)
- **`presets/hyperlight-crystal-clear.json`**：作者「紫夜」调校的 **HyperLight「清透水晶」** 51 项高通透无灰雾液态玻璃参数 + 小横条/Dock 避坑配套建议（纯净无 Token）。
- **`presets/frosty-recommended.prefs`**：与本模块零冲突的 Frosty 精简 3 开关黄金配置。
- **视觉与灵动岛联动**：搭配同作者开源项目 [`HyperOS-iOS26-LiquidGlass`](https://github.com/r3379722985-arch/HyperOS-iOS26-LiquidGlass) 与 [`HyperIsland-iOS`](https://github.com/r3379722985-arch/HyperIsland-iOS)（`v3.3.9-ios.9` 修复纯黑预设常驻 `blurRegions` 迫使整屏降级 GPU `CLIENT` 合成及展开方框白边问题）获得完整液态玻璃与仿 iOS 灵动岛体验。
- **整机复刻手册**：详见 [`docs/FULL_SETUP_GUIDE.md`](docs/FULL_SETUP_GUIDE.md)（含 KernelSU / Vector / HyperLight / HyperIsland-iOS / HyperTweak / LiftArc / 本地 `Qwen3.5-2B-MNN` Vulkan AI 通知摘要 / Work Profile 无报错降噪完整指南）。

---

## 三、快速安装与使用

### 前提
- **Redmi K50 Ultra (`diting`)**，HyperOS / MIUI（Android 13–17；其它高通机型也可关闭动画后使用通用调优）
- 已刷入 **KernelSU**（推荐 v1.0+，支持 WebUI）、**APatch** 或 **Magisk**

### 安装步骤
1. 前往 [Releases](../../releases) 下载最新 `K50U_Deep_Custom_vX.X.X_release.zip`（或通过 Actions 自动构建产出）。
2. 在 KernelSU / APatch / Magisk 管理器中从本地刷入 zip 并重启。
   - 若此前装过旧版 `apple_k50u_toolbox`，安装器会**自动无损迁移配置与自定义素材**，并在 WebUI 顶部提示一键停用旧模块（`apple_k50u_toolbox`、`zram_tune` 等）。
3. 重启后点开模块 **WebUI**：
   - 首次刷入默认全项零侵入（`keep` / `0`）；
   - 想直接复刻同款主力机状态，点击顶部 **「💎 深度定制」** 即可一键应用全套黄金参数！

### 一键套用「💎 深度定制」包含哪些配置？
| 类别 | 生效参数 |
| --- | --- |
| 内存与存储 | `ZRAM_MODE=4g_lz4`（4GB LZ4 + `swappiness=10` + `page-cluster=0`）+ `VM_UFS_TUNE=1`（UFS 128KB） |
| 降噪与省电 | `LOGD_NOISE_FILTER=1`（29 项精准降噪含 `SurfaceFlinger`/`HWUI`/`InputMethodService`）+ `DOZE_CLEAN_ENABLE=1`（25s+90s 二段零常驻清理）+ `IOSEMOJI_SYNC=1`（按需同步）+ `TELEMETRY_KILL=1` + `ADBLOCK_HOSTS=1` |
| 控充与温控 | `THERMAL_GUARD=1`（42℃ 紧急保护）+ `THERMAL_TARGET_TEMP=38`（PI 锁温）+ `SLEEP_CHARGE_WIN=2300_0630` + `LOW_BAT_GUARD=1` |
| 网络与手感 | `TCP_TUNE=1` + `REFRESH_MODE=120`（全局 120Hz）+ `ANIM_SCALE=0.75`（保留原有震动模式不动） |

---

## 四、命令行速查

```sh
TB="/data/adb/modules/k50u_deep_custom/scripts/toolbox.sh"

su -c "sh $TB summary"                  # 一键状态总览
su -c "sh $TB apply_profile deep_custom" # 一键套用「K50U 深度定制」全套方案
su -c "sh $TB set_zram_mode 4g_lz4"     # ZRAM 切换：keep / 4g_lz4 / off
su -c "sh $TB set_vm_ufs_tune 1"        # VM 平滑回收 + UFS 128KB 预读
su -c "sh $TB set_logd_noise_filter 1"  # HyperOS logd 29 Tag 精准降噪（含 SurfaceFlinger/HWUI/InputMethodService）
su -c "sh $TB run_doze_clean"           # 立即执行一次 Doze 白名单清理
su -c "sh $TB sync_iosemoji"            # 立即同步 AppleInputForSogou 配置（未安装自动跳过）
su -c "sh $TB probe_charge"             # 充电底层节点探针
su -c "sh $TB test_charge"              # 控充 3 秒无损实测
su -c "sh $TB audit_system"             # 全机模块冲突与资产校验
su -c "sh $TB restore_all"              # 免卸载一键零侵入复位
```

---

## 五、目录结构

```text
K50U-Deep-Custom/
├── module.prop                    # 模块元信息与 OTA updateJson
├── customize.sh                   # 安装器（支持从 apple_k50u_toolbox 无损迁移）
├── post-fs-data.sh                # SELinux system_file 上下文修正
├── service.sh                     # 开机初始化 + 零常驻任务 + C11 守护原地 exec
├── action.sh                      # KernelSU 快捷按钮（支持防误触/清运存/临时充满/Doze清理）
├── uninstall.sh                   # 卸载自动无损还原全部内核与系统设置
├── native/
│   └── k50u_chgd.c                # 纯 C11 事件驱动单进程控充与 PI 恒温守护源码
├── scripts/
│   ├── charge_lib.sh              # 硬件控充底层库与时区 TZ 导出
│   ├── deep_opt.sh                # ZRAM / VM+UFS / logd 降噪 / 零常驻 Doze 清理引擎
│   └── toolbox.sh                 # WebUI 与 CLI 统一控制入口
├── webroot/
│   └── index.html                 # 单文件毛玻璃 WebUI（零外部依赖）
├── presets/
│   ├── hyperlight-crystal-clear.json  # HyperLight「清透水晶」51 项液态玻璃预设
│   ├── frosty-recommended.prefs       # Frosty 零冲突精简 3 开关配置
│   └── doze-clean-default.list        # 通用脱敏版 Doze 治理默认清单
├── docs/
│   └── FULL_SETUP_GUIDE.md        # 整机生态完整复刻指南
├── tests/
│   ├── test_deep_opt.sh           # Shell 语法 / 架构红线 / 开源脱敏红线 / 预设校验
│   ├── test_tz_export.sh          # musl 静态二进制 POSIX TZ 导出回归
│   └── test_k50u_chgd.sh          # C11 守护状态机与 PI 算法自动化测试（O2 + ASan/UBSan）
├── assets/ & audio_pack/          # 去广告规则 + 可选开机动画与 18 组 iOS 音效
└── .github/workflows/release.yml  # CI 审计 + Zig musl 交叉编译 + 自动打包发版
```

---

## 六、兼容避让与无损卸载

- **自动避让 `Frosty`**：检测到 `Frosty` 启用时，自动避让重叠的 GMS Doze / 基础 Doze / workqueue 项；精准 25 Tag `logd` 降噪与控充/ZRAM 正常独立生效。
- **自动避让 `YH_hosts`**：检测到 `YH_hosts` 启用时跳过内置 Hosts 挂载。
- **平滑接管旧模块与独立脚本**：自动识别 `apple_k50u_toolbox`、`zram_tune`、`zz_bootfix`、`zz_doze_unwl` 与 `service.d/30-doze-clean.sh`、`service.d/40-iosemoji-sync.sh`，支持在 WebUI 一键停用与安全归档。
- **无损卸载**：在管理器中卸载模块并重启，或 WebUI 点击「零侵入复位」，`uninstall.sh` 会自动还原充电节点、限流原值、VM/UFS、`logd`、刷新率、动画倍率、震动快照与禁用组件。

---

## 七、免责声明与开源协议

- 修改内核节点与系统参数存在一定风险，刷入前请做好重要数据备份。
- 本项目**不包含**任何网络代理、密钥伪装或安全环境隐藏类工具，专注设备本地性能、续航、温控与视觉体验调校。
- 原创代码、脚本、C 守护源码、WebUI、预设与文档以 **MIT License** 开源（见 [LICENSE](LICENSE)）；可选美化素材声明见 [NOTICE.md](NOTICE.md)。
