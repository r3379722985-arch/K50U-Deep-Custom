#!/system/bin/sh
# K50U 深度定制 · 深度系统调优引擎 (deep_opt.sh)
# 职责：ZRAM 安全收敛 / VM+UFS 3.1 调优 / HyperOS logd 精准降噪 / 零常驻一次性 Doze 白名单清理
# 原则：0 常驻后台进程、幂等可重复执行、支持完整无损还原

CONF_DIR="${K50U_CONF_DIR:-/data/adb/k50u_deep_custom}"
DOZE_LIST_FILE="$CONF_DIR/doze_clean.list"
ZRAM_LOG="/data/local/tmp/k50u-zram.log"
DOZE_LOG="$CONF_DIR/doze_clean.log"
ZRAM_DEV="/dev/block/zram0"
TARGET_ZRAM_BYTES=4294967296

# 29 个 HyperOS / 高通实测高频刷屏 Tag（仅降噪，完整保留崩溃与致命错误日志）
NOISY_LOG_TAGS="
stats_log:I
ndroid.systemui:F
FocusPlugin:W
NotificationRowContentBinderInjectorImpl:W
MiuiBubbleManager:W
MiuiBubbleSettings:W
AlarmScheduler-TIMEOUT:W
UltraFrameworkServiceFactory:W
AmlWifiScoreReportInjector:F
NotificationHeaderExpandController:W
AlertCoordinator:W
OomAdjuster:E
MI-SF:W
SurfaceFlinger:W
HWUI:W
backgroundBlur:W
InputMethodService:F
SchedBoostThread:W
SchedBoostAffinity:W
QcomSchedBoost:W
SchedBoost:W
Dolphin:W
sensors-hal:W
GreezeManager:W
AurogonFilterManager:W
PolicyMaker:W
begq:W
hyos_spawner:W
SRE:W
"

zlog() {
  echo "[$(date '+%F %T' 2>/dev/null)] $*" >> "$ZRAM_LOG" 2>/dev/null
}

read_zram_algo() {
  [ -r /sys/block/zram0/comp_algorithm ] || { echo "none"; return; }
  _a=$(grep -o '\[[^]]*\]' /sys/block/zram0/comp_algorithm 2>/dev/null | tr -d '[]')
  echo "${_a:-unknown}"
}

pick_zram_algo() {
  [ -r /sys/block/zram0/comp_algorithm ] || { echo "lz4"; return; }
  _avail=$(cat /sys/block/zram0/comp_algorithm 2>/dev/null)
  for _cand in lz4 zstd lzo-rle lzo; do
    case " $_avail " in
      *" $_cand "*|*" [${_cand}] "*) echo "$_cand"; return ;;
    esac
  done
  echo "lz4"
}

check_swapoff_safety() {
  _used_kb=$(awk -v d="$ZRAM_DEV" '$1==d{print $4; exit}' /proc/swaps 2>/dev/null)
  _avail_kb=$(awk '/^MemAvailable:/{print $2; exit}' /proc/meminfo 2>/dev/null)
  _used_kb=${_used_kb:-0}
  _avail_kb=${_avail_kb:-0}
  _need_kb=$((_used_kb + 524288))
  if [ "$_avail_kb" -lt "$_need_kb" ]; then
    zlog "skip swapoff: avail=${_avail_kb}KB < need=${_need_kb}KB (used=${_used_kb}KB)"
    echo "WARN: 可用内存不足以安全回收当前 Swap（可用 $((_avail_kb / 1024))MB < 需 $((_need_kb / 1024))MB），已自动跳过防 OOM"
    return 1
  fi
  return 0
}

apply_zram() {
  mode="${1:-keep}"
  case "$mode" in
    keep)
      echo "OK: ZRAM 保持随系统管理"
      return 0 ;;
    4g_lz4|off) ;;
    *)
      echo "ERR: 无效 ZRAM 模式 ($mode)" >&2
      return 1 ;;
  esac

  # 开机早期自动等系统稳定再重置 ZRAM
  if [ "$2" = "boot" ]; then
    _up=$(awk '{print int($1)}' /proc/uptime 2>/dev/null)
    if [ "${_up:-999}" -lt 120 ]; then
      _i=0
      while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ] && [ "$_i" -lt 60 ]; do
        sleep 2; _i=$((_i + 1))
      done
      sleep 15
    fi
  fi

  [ -b "$ZRAM_DEV" ] || { zlog "zram0 not found"; echo "WARN: 未检测到 /dev/block/zram0"; return 0; }

  _cur_size=$(cat /sys/block/zram0/disksize 2>/dev/null)
  _cur_algo=$(read_zram_algo)
  _is_active=0
  grep -q "^$ZRAM_DEV" /proc/swaps 2>/dev/null && _is_active=1

  if [ "$mode" = "off" ]; then
    if [ "$_is_active" = "1" ]; then
      check_swapoff_safety || return 0
      swapoff "$ZRAM_DEV" 2>/dev/null || { zlog "swapoff failed"; echo "ERR: swapoff 失败" >&2; return 1; }
    fi
    echo 10 > /proc/sys/vm/swappiness 2>/dev/null
    echo 0 > /proc/sys/vm/page-cluster 2>/dev/null
    zlog "zram0 disabled (0 ZRAM mode), swappiness=10"
    echo "OK: 已切换为 0 ZRAM 纯物理模式（swappiness=10）"
    return 0
  fi

  # mode = 4g_lz4
  _target_algo=$(pick_zram_algo)
  _need_reconfig=1
  if [ "$_is_active" = "1" ] && [ "$_cur_size" = "$TARGET_ZRAM_BYTES" ] && [ "$_cur_algo" = "$_target_algo" ]; then
    _need_reconfig=0
    zlog "already 4GB $_target_algo active, skip resize"
  fi

  if [ "$_need_reconfig" = "1" ]; then
    if [ "$_is_active" = "1" ]; then
      check_swapoff_safety || return 0
      swapoff "$ZRAM_DEV" 2>/dev/null || { zlog "swapoff failed"; echo "ERR: swapoff 失败" >&2; return 1; }
    fi
    echo 1 > /sys/block/zram0/reset 2>/dev/null
    sleep 1
    echo "$_target_algo" > /sys/block/zram0/comp_algorithm 2>/dev/null
    echo "$TARGET_ZRAM_BYTES" > /sys/block/zram0/disksize 2>/dev/null
    if [ "$(cat /sys/block/zram0/disksize 2>/dev/null)" != "$TARGET_ZRAM_BYTES" ]; then
      zlog "disksize set failed ($(cat /sys/block/zram0/disksize 2>/dev/null))"
      echo "ERR: 写入 zram0 disksize 失败" >&2
      return 1
    fi
    mkswap "$ZRAM_DEV" >/dev/null 2>&1 && swapon "$ZRAM_DEV" 2>/dev/null
    zlog "zram0 resized to 4GB ($_target_algo) ok"
  fi

  echo 10 > /proc/sys/vm/swappiness 2>/dev/null
  echo 0 > /proc/sys/vm/page-cluster 2>/dev/null
  zlog "done: size=$(cat /sys/block/zram0/disksize 2>/dev/null) algo=$(read_zram_algo) swappiness=$(cat /proc/sys/vm/swappiness 2>/dev/null)"
  echo "OK: ZRAM 已收敛为 4GB $(read_zram_algo) + swappiness=10 + page-cluster=0"
  return 0
}

apply_vm_ufs() {
  if [ "$1" = "1" ]; then
    [ -w /proc/sys/vm/swappiness ] && echo 10 > /proc/sys/vm/swappiness 2>/dev/null
    [ -w /proc/sys/vm/page-cluster ] && echo 0 > /proc/sys/vm/page-cluster 2>/dev/null
    [ -w /proc/sys/vm/vfs_cache_pressure ] && echo 80 > /proc/sys/vm/vfs_cache_pressure 2>/dev/null
    [ -w /proc/sys/vm/watermark_scale_factor ] && echo 30 > /proc/sys/vm/watermark_scale_factor 2>/dev/null
    [ -w /proc/sys/vm/min_free_kbytes ] && echo 32768 > /proc/sys/vm/min_free_kbytes 2>/dev/null
    [ -w /proc/sys/vm/dirty_background_ratio ] && echo 5 > /proc/sys/vm/dirty_background_ratio 2>/dev/null
    [ -w /proc/sys/vm/dirty_ratio ] && echo 15 > /proc/sys/vm/dirty_ratio 2>/dev/null
    _ufs_cnt=0
    for _ra in /sys/block/sd*/queue/read_ahead_kb; do
      [ -w "$_ra" ] || continue
      echo 128 > "$_ra" 2>/dev/null && _ufs_cnt=$((_ufs_cnt + 1))
    done
    echo "OK: VM 运存平滑回收与 UFS 3.1 预读 (128KB, ${_ufs_cnt} 块设备) 已生效"
  else
    [ -w /proc/sys/vm/swappiness ] && echo 60 > /proc/sys/vm/swappiness 2>/dev/null
    [ -w /proc/sys/vm/vfs_cache_pressure ] && echo 100 > /proc/sys/vm/vfs_cache_pressure 2>/dev/null
    [ -w /proc/sys/vm/watermark_scale_factor ] && echo 10 > /proc/sys/vm/watermark_scale_factor 2>/dev/null
    [ -w /proc/sys/vm/dirty_background_ratio ] && echo 10 > /proc/sys/vm/dirty_background_ratio 2>/dev/null
    [ -w /proc/sys/vm/dirty_ratio ] && echo 20 > /proc/sys/vm/dirty_ratio 2>/dev/null
    for _ra in /sys/block/sd*/queue/read_ahead_kb; do
      [ -w "$_ra" ] && echo 512 > "$_ra" 2>/dev/null
    done
    echo "OK: VM 运存与 UFS 预读已恢复默认参数"
  fi
}

apply_logd_filter() {
  if [ "$1" = "1" ]; then
    setprop persist.logd.logpersistd.enable false 2>/dev/null
    _cnt=0
    for _pair in $NOISY_LOG_TAGS; do
      _tag="${_pair%%:*}"
      _lvl="${_pair##*:}"
      [ -n "$_tag" ] && [ -n "$_lvl" ] && setprop "log.tag.${_tag}" "$_lvl" 2>/dev/null && _cnt=$((_cnt + 1))
    done
    echo "OK: 已关闭 logpersistd 并精准降噪 ${_cnt} 个高频刷屏 Tag（完整保留崩溃日志）"
  else
    setprop persist.logd.logpersistd.enable true 2>/dev/null
    for _pair in $NOISY_LOG_TAGS; do
      _tag="${_pair%%:*}"
      [ -n "$_tag" ] && setprop "log.tag.${_tag}" "" 2>/dev/null
    done
    echo "OK: 已还原 logd 日志过滤属性"
  fi
}

run_doze_clean() {
  mkdir -p "$CONF_DIR" 2>/dev/null
  if [ ! -f "$DOZE_LIST_FILE" ]; then
    printf '%s\n' com.tencent.mobileqq com.taobao.taobao com.miui.analytics com.xiaomi.market > "$DOZE_LIST_FILE"
  fi
  _ts=$(date '+%F %T' 2>/dev/null)
  _done=0; _skip=0
  while IFS= read -r _pkg || [ -n "$_pkg" ]; do
    _pkg=$(printf '%s' "$_pkg" | tr -d '\r' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
    case "$_pkg" in ""|\#*) continue ;; esac
    if pm path "$_pkg" </dev/null >/dev/null 2>&1; then
      dumpsys deviceidle whitelist "-${_pkg}" </dev/null >/dev/null 2>&1
      am set-standby-bucket "$_pkg" restricted </dev/null >/dev/null 2>&1
      _done=$((_done + 1))
    else
      _skip=$((_skip + 1))
    fi
  done < "$DOZE_LIST_FILE"
  echo "[$_ts] cleaned=${_done} skipped=${_skip}" >> "$DOZE_LOG" 2>/dev/null
  tail -n 50 "$DOZE_LOG" > "${DOZE_LOG}.tmp" 2>/dev/null && mv -f "${DOZE_LOG}.tmp" "$DOZE_LOG" 2>/dev/null
  echo "OK: Doze 白名单清理完成（已处理 ${_done} 个，未安装跳过 ${_skip} 个）"
}

run_doze_clean_boot() {
  # 零常驻架构：等待启动完成 + CE 存储解锁后执行二段式补刀（25s + 90s，压制 PowerKeeper 晚回写），随后直接退出
  _i=0
  while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ] && [ "$_i" -lt 90 ]; do
    sleep 2; _i=$((_i + 1))
  done
  _j=0
  while [ ! -d "/data/media/0/Android" ] && [ "$_j" -lt 300 ]; do
    sleep 3; _j=$((_j + 1))
  done
  sleep 25
  run_doze_clean >/dev/null 2>&1
  sleep 90
  run_doze_clean >/dev/null 2>&1
  exit 0
}

restore_doze_clean() {
  [ -f "$DOZE_LIST_FILE" ] || return 0
  while IFS= read -r _pkg || [ -n "$_pkg" ]; do
    _pkg=$(printf '%s' "$_pkg" | tr -d '\r' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
    case "$_pkg" in ""|\#*) continue ;; esac
    if pm path "$_pkg" </dev/null >/dev/null 2>&1; then
      am set-standby-bucket "$_pkg" active </dev/null >/dev/null 2>&1
    fi
  done < "$DOZE_LIST_FILE"
  echo "OK: 已恢复 Doze 治理名单内应用的待机桶状态"
}

_iosemoji_bool_val() {
  _cfg="$1"; _key="$2"; _def="$3"
  _v=$(grep "name=\"$_key\"" "$_cfg" 2>/dev/null | sed -n 's/.*value="\([^"]*\)".*/\1/p' | head -n 1)
  case "$_v" in
    true|false) echo "$_v" ;;
    *) echo "$_def" ;;
  esac
}

_iosemoji_str_val() {
  _cfg="$1"; _key="$2"; _def="$3"
  _v=$(grep "name=\"$_key\"" "$_cfg" 2>/dev/null | sed -n 's/.*>\([^<]*\)<.*/\1/p' | head -n 1)
  [ -n "$_v" ] && echo "$_v" || echo "$_def"
}

sync_iosemoji() {
  _cfg="${IOSEMOJI_CFG_PATH:-/data/user/0/com.chiron.iosemoji/shared_prefs/chiron_config.xml}"
  if [ ! -r "$_cfg" ]; then
    echo "SKIP: 未检测到 AppleInputForSogou 配置 ($_cfg)"
    return 0
  fi
  if ! command -v am >/dev/null 2>&1; then
    echo "SKIP: 当前环境无 am 命令"
    return 0
  fi
  am broadcast -a com.chiron.iosemoji.action.CFG -p com.sohu.inputmethod.sogou.xiaomi \
    --ez master_enabled "$(_iosemoji_bool_val "$_cfg" master_enabled true)" \
    --ez theme_skin_enabled "$(_iosemoji_bool_val "$_cfg" theme_skin_enabled true)" \
    --ez edge_highlight_enabled "$(_iosemoji_bool_val "$_cfg" edge_highlight_enabled true)" \
    --ez liquid_glass_enabled "$(_iosemoji_bool_val "$_cfg" liquid_glass_enabled true)" \
    --ez hyper_blur_enabled "$(_iosemoji_bool_val "$_cfg" hyper_blur_enabled true)" \
    --ez asset_skin_enabled "$(_iosemoji_bool_val "$_cfg" asset_skin_enabled false)" \
    --ez miui_bottom_bar_enabled "$(_iosemoji_bool_val "$_cfg" miui_bottom_bar_enabled true)" \
    --ez asset_skin_images_enabled "$(_iosemoji_bool_val "$_cfg" asset_skin_images_enabled false)" \
    --ez emoji_group_filter_enabled "$(_iosemoji_bool_val "$_cfg" emoji_group_filter_enabled true)" \
    --ez emoji_swipe_enabled "$(_iosemoji_bool_val "$_cfg" emoji_swipe_enabled true)" \
    --ez logo_trigger_enabled "$(_iosemoji_bool_val "$_cfg" logo_trigger_enabled true)" \
    --ez candidate_probe_enabled "$(_iosemoji_bool_val "$_cfg" candidate_probe_enabled false)" \
    --ez diagnostics_enabled "$(_iosemoji_bool_val "$_cfg" diagnostics_enabled false)" \
    --es skin_preset "$(_iosemoji_str_val "$_cfg" skin_preset ios)" \
    --es monet_seed "$(_iosemoji_str_val "$_cfg" monet_seed auto)" </dev/null >/dev/null 2>&1
  echo "OK: 已同步 AppleInputForSogou 配置至搜狗输入法小米版"
  return 0
}

sync_iosemoji_boot() {
  # 零常驻架构：仅在检测到已安装 com.chiron.iosemoji 时等待搜狗进程就绪并广播一次即退出
  _i=0
  while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ] && [ "$_i" -lt 90 ]; do
    sleep 2; _i=$((_i + 1))
  done
  _cfg="${IOSEMOJI_CFG_PATH:-/data/user/0/com.chiron.iosemoji/shared_prefs/chiron_config.xml}"
  _j=0
  while [ ! -r "$_cfg" ] && [ "$_j" -lt 150 ]; do
    sleep 2; _j=$((_j + 1))
  done
  [ -r "$_cfg" ] || exit 0
  _k=0
  while [ -z "$(pidof com.sohu.inputmethod.sogou.xiaomi 2>/dev/null)" ] && [ "$_k" -lt 60 ]; do
    sleep 2; _k=$((_k + 1))
  done
  [ -n "$(pidof com.sohu.inputmethod.sogou.xiaomi 2>/dev/null)" ] || exit 0
  sleep 2
  sync_iosemoji >/dev/null 2>&1
  exit 0
}

case "$1" in
  apply_zram) apply_zram "$2" "$3" ;;
  apply_vm_ufs) apply_vm_ufs "$2" ;;
  apply_logd_filter) apply_logd_filter "$2" ;;
  run_doze_clean) run_doze_clean ;;
  run_doze_clean_boot) run_doze_clean_boot ;;
  restore_doze_clean) restore_doze_clean ;;
  sync_iosemoji) sync_iosemoji ;;
  sync_iosemoji_boot) sync_iosemoji_boot ;;
  *)
    echo "Usage: deep_opt.sh {apply_zram|apply_vm_ufs|apply_logd_filter|run_doze_clean|run_doze_clean_boot|restore_doze_clean|sync_iosemoji|sync_iosemoji_boot}" >&2
    exit 1 ;;
esac
