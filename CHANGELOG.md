# Changelog

## v4.1.2 — HyperOS 4 120Hz 三大高频刷屏 Tag 精准降噪 (2026-12-28)

### 新增与优化
- **HyperOS `logd` 精准降噪升级至 29 项**：针对 HyperOS 4 主力机实测新增 3 个 120Hz 级高频日志风暴源（完整保留崩溃与致命错误日志）：
  - `InputMethodService:F`：压制 HyperOS 4（Android 17）下搜狗输入法小米版在每次 `afterComputeInsets` 刷出 `ClassNotFoundException: com.miui.inputmethod.InputMethodBottomManager` 的万级异常堆栈风暴；
  - `HWUI:W`：压制平滑圆角路径在 `SystemUI` 等系统进程中每 8ms 触发的 `DDRE Debug DrawPath: smoothCornerEnabled = true` 调试刷屏；
  - `backgroundBlur:W`：压制 `SystemUI` 每帧触发的 `setMiViewMaterialType not update,0` 调试日志。
- **整机生态手册同步**：更新 `docs/FULL_SETUP_GUIDE.md` 中 `HyperIsland-iOS v3.3.9-ios.9` 零模糊纯黑预设与 HWC `DEVICE` 硬件合成避坑说明。

---

## v4.1.1 — 修复 Android `mksh` 状态显示偏差 (2026-12-27)

### 修复
- **修复 4GB ZRAM 在 WebUI/审计中显示为 `0MB`**：Android `mksh` 的 `$(( ... ))` 为 32 位有符号整数，`4294967296`（`2^32`）直接相除会溢出归零；改为通过 `read_zram_mb()` 调用 `awk` 64 位浮点换算，精准显示 `4096 MB`（`4.0 GB`）。
- **修复 `/proc/sys/vm/swappiness` 被截断为单数字（`10` 显示成 `1`）**：Android `mksh` 内建 `read` 按 1 字节系统调用读取 `/proc/sys/*`（`proc_dointvec`）会在首字节后直接 EOF；在 `charge_lib.sh` 的 `read_num()` 中对 `/proc/*` 改用整缓冲 `cat` 读取，同时保持 `/sys/*` 零 fork 快速读取。

---

## v4.1.0 — 降噪/Doze 二段强化、输入法同步集成与 HyperOS 4 生态对齐 (2026-12-27)

基于多日 HyperOS 4 主力机实测反馈，进一步收束零散优化脚本并同步最新视觉与 AI 生态方案：

### 新增
- **HyperOS `logd` 精准降噪升级至 26 项**：新增 `SurfaceFlinger:W`，消除 HyperOS 4 上 `SurfaceFlinger` 高频 debug/info 刷屏日志，继续完整保留崩溃日志。
- **零常驻 Doze 清理升级为「二段式补刀」**：开机解锁后执行 **25s + 90s** 两轮清理（压制 MIUI PowerKeeper 晚回写白名单），两轮完成后立即退出（依然 0 常驻后台开销）。
- **内置 `AppleInputForSogou` 开机一次性同步 (`IOSEMOJI_SYNC`)**：收束原独立 `40-iosemoji-sync.sh` 脚本为通用脱敏模块能力（WebUI 独立开关 + 一键「同步」按钮 + `toolbox.sh sync_iosemoji`），仅检测到 `com.chiron.iosemoji` 时触发，未安装自动跳过零开销，修复 Android 17 包可见性隔离导致的搜狗冷启动回退默认态问题。
- **独立 `service.d` 脚本识别与安全归档**：冲突检测、`audit_system` 与一键停用现在会同时识别 `/data/adb/service.d/30-doze-clean.sh` 与 `40-iosemoji-sync.sh`，一键停用时安全归档至 `/data/adb/k50u_deep_custom/legacy_service_d_bak/` 而非粗暴删除。

### 修复与优化
- **全局 120Hz 双命名空间补全**：`apply_refresh` 同步写入 `secure user_refresh_rate`，对齐 HyperOS 4 `system`/`secure` 双表行为。
- **预设与整机复刻手册全面升级**：
  - `presets/hyperlight-crystal-clear.json` 保留 51 项核心液态玻璃参数，补充 `gesture_line_material="none"`、`rust_dock_enabled=false`、`enable_soft_glass_material=false` 等实测配套避坑项；
  - `docs/FULL_SETUP_GUIDE.md` 全面更新至最新实测生态：`HyperIsland-iOS v3.3.9-ios.7`（OS4 液态玻璃防返闪与色偏修复、纯黑隐藏挖孔选型）、`HyperTweak v1.9.3-fix`、`LiftArc v1.0.26`、`HyperDigest v2.8.5`（本地 `Qwen3.5-2B-MNN` + `Vulkan` 按需推理）、`iLayoutSettings v1.2`、`hyperOSNotImportant v0.6.1`、`InstallerX-Revived 26.09`、`HyperRoundCorners v0.3.4`、Vector 标准作用域表、三处预测性返回统一关闭与 `MILLET_NO_RESTRICT_APP` 保活核对。
- **CI 回归测试增强 (`tests/test_deep_opt.sh`)**：新增 `SurfaceFlinger:W`、二段 Doze (`25s + 90s`)、`sync_iosemoji` 未安装安全跳过、`module.prop`/`update.json` 版本号联动校验与更严格的脱敏红线规则。

---

## v4.0.0 — 「K50U 深度定制」整合开源版 (2026-12-24)

基于 `K50U-Toolbox v3.7.3` 全面重构与整合，将多套独立优化收束为单一开源模块与完整生态预设仓库：

### 新增
- **独立深度调优引擎 (`scripts/deep_opt.sh`)**：
  - **ZRAM 智能收敛**：新增 `keep` / `4g_lz4`（4GB LZ4 + `swappiness=10` + `page-cluster=0`）/ `off` 三档，执行 `swapoff` 前内置 `MemAvailable > swapUsed + 512MB` 防 OOM 安全校验与算法自动探测。
  - **VM & UFS 3.1 调优**：整合平滑内存回收参数（`vfs_cache_pressure=80`、`watermark_scale_factor=30`、`min_free_kbytes=32768`、`dirty_ratio=15/5`）与动态 UFS 块设备 `read_ahead_kb=128`。
  - **HyperOS `logd` 25 项刷屏精准降噪**：停用 `logpersistd` 并精准压制 25 个高频系统刷屏 Tag，保留崩溃日志，独立于 Frosty 避让生效。
  - **零常驻开机一次性 Doze 白名单治理**：吸收原 `30-doze-clean.sh`，开机等待 CE 解锁 + 25s 后一次性移出白名单并设 `restricted` 桶，随后立即退出（0 常驻开销），支持 WebUI 可视化勾选名单与一键补刀。
- **WebUI v4.0.0 升级**：
  - 新增 **「💎 深度定制」** 主推一键档案，直接套用全套主力机黄金调优组合；
  - 新增「K50U 深度系统调优引擎」专属卡片，实时显示 ZRAM 大小/算法、`swappiness`、UFS `read_ahead_kb` 与 Doze 治理名单数量；
  - KSU 快捷按钮 (`action.sh`) 新增 `doze_clean` 模式；
  - 冲突检测横幅与一键停用升级支持识别旧版 `apple_k50u_toolbox` 与 `zram_tune`。
- **平滑无损迁移**：首次安装自动从旧目录 `/data/adb/apple_k50u_toolbox/` 无损迁移配置、名单与自定义素材。
- **配套预设与整机文档**：
  - 新增 `presets/hyperlight-crystal-clear.json`（HyperLight「清透水晶」51 项纯净预设）
  - 新增 `presets/frosty-recommended.prefs`（Frosty 零冲突精简 3 开关配置）
  - 新增 `presets/doze-clean-default.list`（脱敏通用 Doze 治理清单）
  - 新增 `docs/FULL_SETUP_GUIDE.md`（整机生态完整复刻指南）
- **CI 与安全回归增强**：
  - 新增 `tests/test_deep_opt.sh` 覆盖 Shell 语法、零 CRLF、架构红线、开源脱敏红线与预设 JSON 校验。

### 修复与优化
- 修复 `apply_refresh 120` 原先写入 `system miui_refresh_rate` 的命名空间偏差，改为同步写入 `secure miui_refresh_rate=120` 与 `system is_smart_fps=0`，切回 `auto`/`keep` 自动恢复 `is_smart_fps=1`。
- 强化 `apply_telemetry_kill`，同步管控 `secure upload_log_pref` 与 `upload_debug_log_pref`。
- 强化 `uninstall.sh` 与 `restore_all`，卸载与复位时完整还原 VM/UFS、`logd`、Doze 待机桶、刷新率与遥测开关。
- 全面隐私脱敏：彻底剔除所有个人 Token、设备 UUID、个人专属包名、系统属性伪装及代理相关配置。

---

## v3.7.3 — 原 `K50U-Toolbox` 旗舰底座 (2026-12-08)
- 纯 C11 事件驱动单进程守护 (`k50u_chgd`)：Netlink + inotify + signalfd 拔线 0 轮询。
- 整数 PI + 温升斜率前馈恒温闭环控流、定时睡眠慢充与 POSIX `TZ` 导出防 UTC 误判。
- 毛玻璃 WebUI、18 组 iOS 拟真音效、白苹果开机动画、去广告 Hosts、开机自愈与全机审计。
