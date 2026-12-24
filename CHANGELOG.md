# Changelog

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
