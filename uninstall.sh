#!/system/bin/sh
MODDIR="${0%/*}"
CONF_DIR="/data/adb/k50u_deep_custom"

# 1. Stop running charging daemon cleanly before deleting config dir
_dp=""
[ -f "$CONF_DIR/daemon.pid" ] && _dp=$(cat "$CONF_DIR/daemon.pid" 2>/dev/null | tr -dc '0-9')
if [ -n "$_dp" ] && kill -0 "$_dp" 2>/dev/null && tr '\0' ' ' < "/proc/$_dp/cmdline" 2>/dev/null | grep -qE "k50u_deep_custom/service\.sh|k50u_chgd"; then
  kill "$_dp" 2>/dev/null
  sleep 1
  kill -0 "$_dp" 2>/dev/null && kill -9 "$_dp" 2>/dev/null
fi
for _pdir in /proc/[0-9]*; do
  _pid="${_pdir##*/}"
  [ "$_pid" = "$$" ] && continue
  if tr '\0' ' ' < "$_pdir/cmdline" 2>/dev/null | grep -qE "k50u_deep_custom/service\.sh|k50u_chgd"; then
    kill "$_pid" 2>/dev/null
    sleep 1
    kill -0 "$_pid" 2>/dev/null && kill -9 "$_pid" 2>/dev/null
  fi
done

# 2. Restore hardware charging & current limit nodes
for n in /sys/class/qcom-battery/bypass_charging_enable /sys/class/qcom-battery/input_suspend /sys/class/power_supply/battery/input_suspend; do
  [ -f "$n" ] && { chmod 644 "$n" 2>/dev/null; echo 0 > "$n" 2>/dev/null; }
done
if [ -f "$CONF_DIR/.night_chg_owned" ] && [ -f "/sys/class/qcom-battery/night_charging" ]; then
  chmod 644 /sys/class/qcom-battery/night_charging 2>/dev/null
  echo 0 > /sys/class/qcom-battery/night_charging 2>/dev/null
fi
for n in /sys/class/power_supply/battery/charging_enabled /sys/class/power_supply/battery/battery_charging_enabled; do
  [ -f "$n" ] && { chmod 644 "$n" 2>/dev/null; echo 1 > "$n" 2>/dev/null; }
done
ORIG_MA="$CONF_DIR/.orig_charge_limit"
if [ -f "$ORIG_MA" ]; then
  while IFS='|' read -r nd vl _ou; do
    [ -f "$nd" ] && [ -n "$vl" ] && echo "$vl" > "$nd" 2>/dev/null
  done < "$ORIG_MA"
fi

# 3. Re-enable packages disabled by telemetry kill
LIST="$CONF_DIR/disabled_pkgs.list"
if [ -f "$LIST" ]; then
  while IFS= read -r pkg || [ -n "$pkg" ]; do
    pkg=$(printf '%s' "$pkg" | tr -d '\r')
    [ -n "$pkg" ] && pm enable "$pkg" </dev/null >/dev/null 2>&1
  done < "$LIST"
fi

# 4. Restore system settings & deep_opt changes
GMS_DOZE=0; DOZE_MODE=keep; REFRESH_MODE=keep; ANIM_SCALE=keep
VM_UFS_TUNE=0; LOGD_NOISE_FILTER=0; DOZE_CLEAN_ENABLE=0; TELEMETRY_KILL=0
[ -f "$CONF_DIR/config.conf" ] && . "$CONF_DIR/config.conf"

if [ "$REFRESH_MODE" != "keep" ]; then
  settings delete system min_refresh_rate </dev/null 2>/dev/null
  settings delete system peak_refresh_rate </dev/null 2>/dev/null
  settings put system is_smart_fps 1 </dev/null 2>/dev/null
fi
if [ "$ANIM_SCALE" != "keep" ]; then
  settings put global window_animation_scale 1.0 </dev/null 2>/dev/null
  settings put global transition_animation_scale 1.0 </dev/null 2>/dev/null
  settings put global animator_duration_scale 1.0 </dev/null 2>/dev/null
fi
if [ "$TELEMETRY_KILL" = "1" ]; then
  settings put secure upload_log_pref 1 </dev/null 2>/dev/null
  settings put secure upload_debug_log_pref 1 </dev/null 2>/dev/null
fi
if [ "$VM_UFS_TUNE" = "1" ] && [ -f "$MODDIR/scripts/deep_opt.sh" ]; then
  sh "$MODDIR/scripts/deep_opt.sh" apply_vm_ufs 0 >/dev/null 2>&1
fi
if [ "$LOGD_NOISE_FILTER" = "1" ] && [ -f "$MODDIR/scripts/deep_opt.sh" ]; then
  sh "$MODDIR/scripts/deep_opt.sh" apply_logd_filter 0 >/dev/null 2>&1
fi
if [ "$DOZE_CLEAN_ENABLE" = "1" ] && [ -f "$MODDIR/scripts/deep_opt.sh" ]; then
  sh "$MODDIR/scripts/deep_opt.sh" restore_doze_clean >/dev/null 2>&1
fi
if [ ! -d "/data/adb/modules/Frosty" ] || [ -f "/data/adb/modules/Frosty/disable" ]; then
  [ "$GMS_DOZE" = "1" ] && dumpsys deviceidle whitelist +com.google.android.gms </dev/null >/dev/null 2>&1
  [ "$DOZE_MODE" != "keep" ] && settings delete global device_idle_constants </dev/null >/dev/null 2>&1
fi

# 5. Restore vibration snapshot
VIB_BK="$CONF_DIR/vibrate_backup.conf"
if [ -f "$VIB_BK" ]; then
  while IFS='=' read -r _vk _vv || [ -n "$_vk" ]; do
    _vk=$(printf '%s' "$_vk" | tr -cd 'a-zA-Z0-9_')
    [ -z "$_vk" ] && continue
    _vv=$(printf '%s' "$_vv" | tr -d '\r\n')
    if [ -z "$_vv" ] || [ "$_vv" = "null" ]; then
      settings delete system "$_vk" </dev/null 2>/dev/null
    else
      settings put system "$_vk" "$_vv" </dev/null 2>/dev/null
    fi
  done < "$VIB_BK"
fi

rm -rf "$CONF_DIR" /data/local/tmp/k50u-zram.log
