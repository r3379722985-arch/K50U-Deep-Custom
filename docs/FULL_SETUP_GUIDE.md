# K50U 深度定制 · 整机生态完整复刻指南

本指南记录如何从零完整复刻 **Redmi K50 Ultra (`diting`) · HyperOS** 的主力机深度定制方案，涵盖：**底层 Root 框架 → 本模块核心调优 → Frosty 精简协同 → 液态玻璃全套视觉 → 日常冻结与工作空间隔离**。

---

## 一、底层参考环境

| 组件 | 参考版本 / 方案 | 说明 |
| --- | --- | --- |
| 机型 | Redmi K50 Ultra (`diting` / 12GB RAM) | SM8475 (骁龙 8+ Gen 1) |
| 系统 | HyperOS 4 (Android 17) | HyperOS 2/3/4 均兼容核心调优 |
| Root 方案 | KernelSU + Hybrid Mount | 需支持 WebUI 与 systemless 挂载 |
| Zygisk / Hook | Zygisk Next + Vector (LSPosed 兼容) | 用于加载 HyperLight 等美化模块 |
| 防变砖兜底 | 自动救砖类模块（可选） | 建议刷机调试期常备 |

---

## 二、核心性能与续航调优（本模块）

1. 刷入最新 Release 的 **`K50U_Deep_Custom_v4.1.2_release.zip`** 并重启。
2. 如果之前装过旧版 `apple_k50u_toolbox`、`zram_tune` 或独立的 `service.d/30-doze-clean.sh`、`service.d/40-iosemoji-sync.sh`，进入 WebUI 后点击顶部黄色横幅的 **「一键停用」**（独立脚本会自动归档至 `/data/adb/k50u_deep_custom/legacy_service_d_bak/`），避免重复执行。
3. 点击 WebUI 顶部的 **「💎 深度定制」** 一键应用全套主力机调校：
   - **ZRAM**：收敛为 **4GB LZ4** + `swappiness=10` + `page-cluster=0`（避免原厂大 ZRAM 反复压缩拖慢前台，同时留足后台与本地大模型运行缓冲）
   - **VM / UFS 3.1**：`read_ahead_kb=128` + `vfs_cache_pressure=80` + 平滑脏页与水位线参数
   - **`logd` 29 项精准降噪**：压制含 `SurfaceFlinger:W`、`HWUI:W`、`backgroundBlur:W`、`InputMethodService:F` 在内的 29 个高频刷屏系统 Tag，降低后台 I/O 唤醒，同时保留完整崩溃日志
   - **零常驻二段式 Doze 治理**：开机解锁后延迟 **25 秒 + 90 秒** 两轮补刀清理白名单高耗电应用并设 `restricted`（压制 PowerKeeper 晚回写），执行完自动退出，可在 WebUI「名单」中自由增删
   - **AppleInputForSogou 开机同步**：检测到安装 `com.chiron.iosemoji` 且搜狗进程就绪后一次性广播同步配置并退出，未安装则零开销跳过
   - **控充恒温**：C11 纯事件驱动守护，拔线 0 轮询；PI 38℃ 恒温闭环 + 23:00–06:30 睡眠慢充 + 42℃ 紧急停充 + 低电量 ≤20% 护航
   - **显示与遥测**：锁定全局 120Hz（同步 `system/secure user_refresh_rate`、`secure miui_refresh_rate` 与 `is_smart_fps=0`）+ `0.75x` 动画阻尼 + 关闭 MIUI 遥测/Wi-Fi与BLE常驻扫描 + Systemless 轻量去广告 Hosts

---

## 三、搭配 Frosty（零冲突极简方案）

如果希望进一步压制 GMS 后台唤醒，可搭配开源模块 **Frosty**，但务必按 [`presets/frosty-recommended.prefs`](../presets/frosty-recommended.prefs) **仅开启以下 3 项**，其余全部关闭以免与本模块打架：

```ini
ENABLE_CUSTOM_APP_DOZE=1
DISABLE_TELEMETRY=1
DISABLE_BACKGROUND=1
```

> 本模块检测到 Frosty 启用时会自动避让重叠项，不会产生双投票或反复覆盖。

---

## 四、液态玻璃全套视觉复刻

### 1. 图标、灵动岛胶囊与状态栏静态 RRO
- 配套使用同作者开源项目：**[`HyperOS-iOS26-LiquidGlass`](https://github.com/r3379722985-arch/HyperOS-iOS26-LiquidGlass)**
  - 含 633 款融合图标 + 静态 RRO（灵动岛胶囊 / 控制中心 / 状态栏 37 枚）+ GitHub Actions 云端一键出包。

### 2. HyperLight「清透水晶」液态玻璃参数（实测 `v1.2.6(API-102)-LiquidGlass`）
在 Vector 中启用 `HyperLight` 后，参考 [`presets/hyperlight-crystal-clear.json`](../presets/hyperlight-crystal-clear.json) 导入或对照配置「**清透水晶**」（51 项参数，作者：紫夜），并务必核对以下配套设置：

1. **控制中心未启用图标颜色模式**：设为 **「跟随系统」**（`control_center_icon_color=2`，浅色白底自动深图标、深色壁纸自动白图标，杜绝白底看不清）。
2. **第三方主题下强制启用柔光玻璃**：开启（`force_soft_glass_under_theme=true`），但全局保持液态玻璃路线（`enable_soft_glass_material=false`）。
3. **小横条材质 & Dock 避坑**：小横条材质设为 **`none`**（`gesture_line_material="none"`，避免与 `VRI-NavigationBar0` 窗口渲染打架）；HyperOS 4 实测内置 Dock（`rust_dock_enabled`）不生效，保持 `false` 即可。
4. **全局背景模糊度**：推荐 `10`（可按个人喜好在 `0–30` 微调，追求高通透不发闷）。
5. **锁屏通知中心一体**（可选）：若开启，建议同步将下拉背景模糊度调至 `15` 左右以保持通透层次；音量条优化开启（`volume_bar_optimize_enabled=true`）。

### 3. 仿 iOS 灵动岛与实用 Vector / KSU 模块生态
- **[`HyperIsland-iOS`](https://github.com/r3379722985-arch/HyperIsland-iOS)（同作者开源分支，推荐 `v3.3.9-ios.9+`，GPL-3.0）**：
  - **`v3.3.9-ios.9` 核心修复**：内置「纯黑灵动岛」预设改为原生零模糊材质 + 系统自适应描边，且底层自动拦截 `100%` 不透明高斯材质向 `SurfaceFlinger` 提交不可见 `blurRegions`，避免常驻岛迫使整屏 120Hz 应用退出低功耗 `DEVICE` 硬件合成、同时根治展开卡片方框白边；叠加 `ios.7–ios.8` 的 OS4 液态玻璃防返闪、共享息屏广播门控与 AI 摘要防重弹修复。
  - **日常外观选型建议**：OLED 挖孔屏日常推荐内置 **「纯黑灵动岛（原生零模糊）」**（保持整屏 100% `DEVICE` 硬件合成最省电，且展开圆角零穿帮）；喜欢玻璃质感可切「烟熏暗色液态玻璃」。
  - **卸载重装必查**：重装后务必核对 `MILLET_NO_RESTRICT_APP` 墓碑保活白名单与下方 Vector 9 项标准作用域。
- **系统细节与相机解锁 — `HyperTweak`（实测 `v1.9.3-fix`）**：
  - **相机解锁**：开启徕卡风格/水印（`leica`）、超清画质、全快门音、智能构图、内容凭证、自拍设置。
  - **控制中心与状态栏净化**：隐藏 VoLTE / VoWiFi / Wi-Fi 与蜂窝上下行小箭头、设备中心单行显示、隐藏安全中心底栏、亮度/音量滑块显示百分比、应用独立音量、蜂窝详情 5G 开关、悬浮底栏、媒体卡片滑动、锁屏充电详情。
  - **返回手势一致**：预测性返回风格设为 `0`（关闭）。
- **锁屏交互与圆角 — `LiftArc`（`v1.0.26`）+ `HyperRoundCorners`（`v0.3.4`）+ `iLayoutSettings`（`v1.2`）**：
  - `LiftArc` 推荐参数：`show_handle=true`、`handle_wide=true`、`parallax=true`、`flick_unlock=true`（`flick_velocity=1100`、`unlock_ms=320`）、`arc_enabled=true`、`arc_dim=true`（`dim_strength=0.5`）、`top_right_handle=true`，关闭 `glass_live=false` / `blur_enabled=false` 以避免锁屏额外渲染负担。
  - `HyperRoundCorners`（KSU 模块）：提供 G2 连续曲率屏幕圆角与柔和胶囊贴合。
  - `iLayoutSettings`：仿 iOS 设置首页卡片分组布局。
- **端侧离线 AI 通知摘要与通知/安装增强（仅主空间 User 0 启用）**：
  - **`HyperDigest`（实测 `v2.8.5`）+ 本地 `Qwen3.5-2B-MNN`**：端侧离线通知 AI 摘要，推荐引擎 `MNN` + **`Vulkan` GPU 后端**、关闭常驻加载（`always_load_model=false`，按需推理不占常驻运存）、亮屏摘要与分组聚合开启（`recap_min_length=50`、`wait_seconds=15`、`notification_threshold=2`），并将其加入 `MILLET_NO_RESTRICT_APP` 防墓碑杀推理任务。
  - **`InstallerX-Revived`（实测 `26.09`）**：接管系统默认安装器，过渡动画设为 `"none"` 与全局关闭预测性返回保持统一。
  - **`hyperOSNotImportant`（实测 `v0.6.1`）**：澎湃不重要通知智能收纳。
- **输入法与日常冻结**：
  - **`AppleInputForSogou`（`com.chiron.iosemoji` `v2.3.3`）**：搜狗输入法小米定制版果味皮肤、液态玻璃与 Emoji 适配；本模块 `v4.1.0` 已内置零常驻开机一次性同步（`IOSEMOJI_SYNC=1`），并在 WebUI 提供手动「同步」按钮（若软重启过 `com.android.systemui` 后输入法回退默认态，点一下同步即恢复）。
  - **`AnyDoor`**（传送门增强）与 **`Hail（雹）`**（Root/Shizuku 冻结低频重型应用）。

### 4. Vector 模块标准作用域与全局一致性清单

| 模块包名 | 推荐 Vector 作用域（User 0） |
| --- | --- |
| `com.kiminonawa.HyperLight` | `system`, `com.android.systemui`, `miui.systemui.plugin`, `com.miui.home`, `com.miui.aod`, `com.miui.miwallpaper`, `com.android.settings`, `com.miui.securitycenter` |
| `io.github.hyperisland` | `com.android.systemui`, `com.android.settings`, `com.android.providers.downloads`, `com.milink.service`, `com.miui.screenrecorder`, `com.miui.screenshot`, `com.miui.securitycenter`, `com.xiaomi.xmsf`, `io.github.hyperisland` |
| `com.takekazex.hypertweak` | `system`, `com.android.systemui`, `miui.systemui.plugin`, `com.miui.home`, `com.miui.aod`, `com.android.settings`, `com.android.camera`, `com.lbe.security.miui` |
| `io.github.an8andex.hyperdigest` | `system`, `com.android.systemui`, `com.android.settings`, `com.miui.notification`, `io.github.an8andex.hyperdigest` |
| `io.github.miyupyxh.liftarc` | `com.android.systemui` |
| `io.github.mchipta.settingslayout` | `com.android.settings` |
| `io.github.soulpursuit.notimportant` | `com.android.systemui`, `com.android.settings` |
| `com.chiron.iosemoji` | `com.sohu.inputmethod.sogou.xiaomi` |

- **三处统一关闭预测性返回手势（推荐）**：
  1. 系统级：`settings put global enable_back_animation 0`
  2. `HyperTweak`：`predictive_back_style=0`
  3. `InstallerX-Revived`：动画设为 `"none"`
- **墓碑保活白名单核对（`MILLET_NO_RESTRICT_APP`）**：
  - 建议确保 `io.github.hyperisland` 与 `io.github.an8andex.hyperdigest`（及常驻音乐/辅助类 App）在 `settings get system MILLET_NO_RESTRICT_APP` 中，避免息屏后被 HyperOS 墓碑机制误冻。

---

## 五、进阶：HyperOS 4 工作空间隔离（Work Profile）

如果希望把部分应用隔离到独立工作资料（类似“应用沙盒/双开空间”）：

1. **推荐使用开源的 OwnDroid（Device / Profile Owner）**，不推荐 Shelter（Shelter 在 HyperOS 4 / Android 17 上容易黑屏卡死）。
2. 在 OwnDroid 中创建 **Work Profile（工作资料）**，只克隆需要隔离的少数应用与一个轻量浏览器/输入法，避免全量同步系统软件增加后台开销。
3. **跨空间导出文件的正确路径（重要避坑）**：
   - 在主用户（User 0）下用 MT 管理器等 Root 文件管理器访问工作空间（通常为 User 10）文件时，**不要打开 `/storage/emulated/10`**（受 Android FUSE 隔离限制，即使 Root 也会报空或 `Permission denied`）；
   - 请直接访问 **`/data/media/10/`**（例如 `/data/media/10/Download/`），复制到主用户的 **`/storage/emulated/0/Download/`** 即可被相册/文件管理即时索引；
   - 或者在 OwnDroid → `Work profile` → `Cross-profile intent filter` 中按需放行 `ACTION_SEND`（工作空间 → 个人空间），直接通过系统分享菜单导出。
4. **Work Profile（User 10）双弹窗与后台崩溃降噪（强烈推荐）**：
   - HyperOS 4 创建工作资料（User 10）后，部分系统组件会在双空间重复响应或因跨用户权限不足反复崩溃，可仅针对 `--user 10` 执行以下无损收敛（完全不影响主空间 User 0）：
     ```sh
     # 1. 解决收到短信时主空间与工作空间同时响两次通知
     pm hide --user 10 com.android.mms

     # 2. 解决插拔充电器 / 低电量时系统弹窗弹两次
     pm disable --user 10 com.miui.powerkeeper/com.miui.powerkeeper.powerchecker.PowerSaveService

     # 3. 消除 User 10 开机与后台循环崩溃耗电
     pm disable-user --user 10 com.miui.powerinsight
     pm disable --user 10 com.google.android.gms/com.google.android.gms.personalsafety.service.PSAService
     ```

---

## 六、日常维护小贴士

- **定期检查僵尸日志**：长期使用后可在 WebUI 点「清空崩溃转储日志」与「清理 OTA 缓存」；微信/QQ 等大型通讯软件的 `xlog` 运行日志会持续增长，可定期按需清理历史日期日志（注意保留 `.mmap3` 内存映射文件）。
- **双清/换包前先做快照**：在 WebUI 点 **「环境清单快照」** 会自动在 `Download/` 生成 `k50u_deep_custom_bundle.tar.gz`（含全部配置、游戏/ART/Doze 名单），重刷模块后点「恢复配置备份」即可经白名单安全清洗后一键还原。
