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

1. 刷入最新 Release 的 **`K50U_Deep_Custom_v4.0.0_release.zip`** 并重启。
2. 如果之前装过旧版 `apple_k50u_toolbox` 或独立的 `zram_tune`，进入 WebUI 后点击顶部黄色横幅的 **「一键停用」**，避免重复执行。
3. 点击 WebUI 顶部的 **「💎 深度定制」** 一键应用全套主力机调校：
   - **ZRAM**：收敛为 **4GB LZ4** + `swappiness=10` + `page-cluster=0`（避免原厂大 ZRAM 反复压缩拖慢前台，同时留足后台与本地大模型运行缓冲）
   - **VM / UFS 3.1**：`read_ahead_kb=128` + `vfs_cache_pressure=80` + 平滑脏页与水位线参数
   - **`logd` 精准降噪**：压制 25 个高频刷屏系统 Tag，降低后台 I/O 唤醒，同时保留完整崩溃日志
   - **零常驻 Doze 治理**：开机解锁后延迟 25 秒一次性清理白名单高耗电应用并设 `restricted`，执行完自动退出，可在 WebUI「名单」中自由增删
   - **控充恒温**：C11 纯事件驱动守护，拔线 0 轮询；PI 38℃ 恒温闭环 + 23:00–06:30 睡眠慢充 + 42℃ 紧急停充 + 低电量 ≤20% 护航
   - **显示与遥测**：锁定全局 120Hz + `0.75x` 动画阻尼 + 关闭 MIUI 遥测/Wi-Fi与BLE常驻扫描 + Systemless 轻量去广告 Hosts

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

### 2. HyperLight「清透水晶」液态玻璃参数
在 Vector 中启用 `HyperLight` 后，参考 [`presets/hyperlight-crystal-clear.json`](../presets/hyperlight-crystal-clear.json) 导入或对照配置「**清透水晶**」（51 项参数，作者：紫夜），并务必核对以下 4 项配套设置：

1. **控制中心未启用图标颜色模式**：设为 **「跟随系统」**（`control_center_icon_color=2`，浅色白底自动深图标、深色壁纸自动白图标，杜绝白底看不清）。
2. **第三方主题下强制启用柔光玻璃**：开启（`force_soft_glass_under_theme=true`）。
3. **全局背景模糊度**：推荐 `10`（可按个人喜好在 `0–30` 微调，追求高通透不发闷）。
4. **锁屏通知中心一体**（可选）：若开启，建议同步将下拉背景模糊度调至 `15` 左右以保持通透层次。

### 3. 仿 iOS 灵动岛与实用 Vector 模块生态
- **[`HyperIsland-iOS`](https://github.com/r3379722985-arch/HyperIsland-iOS)**（同作者开源分支，GPL-3.0）：
  - 内置「纯黑灵动岛 / 液态玻璃」一键预设、`0~1.5` 平滑连续曲率圆角、双内容常驻岛（时间 + 自适应电量环）、热点岛（连接数 + 热点独立接口网速/流量，息屏 0 轮询）、纯净零遥测。
  - 注意：卸载重装模块后需核对 `settings get system MILLET_NO_RESTRICT_APP` 保活白名单与 Vector 9 项标准作用域。
- **控制中心、设置与相机交互增强**：
  - `iLayoutSettings`（仿 iOS 设置首页卡片分组布局）、`LiftArc`（相机与控制细节解锁）、`HyperRoundCorners`（屏幕圆角曲线贴合）。
- **本地 AI 通知摘要与安装器增强（仅主空间 User 0 启用）**：
  - **`HyperDigest` + 本地 `Qwen3.5-2B-MNN`**：端侧离线通知 AI 摘要，推荐关闭常驻加载模型（`always_load_model=false`），按需推理不占常驻运存。
  - **`InstallerX-Revived`**：接管系统默认安装器，若已全局关闭预测性返回手势（`predictive_back_gesture=0`），建议将其动画也设为 `"none"` 保持统一。
  - **`hyperOSNotImportant`**：澎湃不重要通知智能收纳。
- **输入法与日常冻结**：
  - **`AppleInputForSogou`（`com.chiron.iosemoji`）**：搜狗输入法小米定制版果味皮肤、液态玻璃与 Emoji 适配；Android 17（`user` 构建）下若因包可见性隔离导致冷启动 `config provider: no cursor` 回退默认态，可打开一次模块主界面或在开机解锁后通过 `am broadcast -a com.chiron.iosemoji.action.CFG -p com.sohu.inputmethod.sogou.xiaomi` 同步 `chiron_config.xml` 键值。
  - **`AnyDoor`**（传送门增强）与 **`Hail（雹）`**（Root/Shizuku 冻结低频重型应用）。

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
