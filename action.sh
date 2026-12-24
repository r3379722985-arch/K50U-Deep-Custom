#!/system/bin/sh
MODDIR="${0%/*}"
TOOLBOX="$MODDIR/scripts/toolbox.sh"
CONF_FILE="/data/adb/k50u_deep_custom/config.conf"
ACTION_MODE="lock"
[ -f "$CONF_FILE" ] && . "$CONF_FILE"
: "${ACTION_MODE:=lock}"

echo "============================================"
echo "  💎 K50U 深度定制 v4.0.0 · 快捷操作"
echo "============================================"
case "$ACTION_MODE" in
  ram_boost)
    echo "🚀 模式：一键整理物理运存与页缓存"
    sh "$TOOLBOX" ram_boost ;;
  toggle_override)
    echo "🔋 模式：切换出门临时充满（物理拔线自动复位）"
    sh "$TOOLBOX" toggle_override ;;
  doze_clean)
    echo "🌙 模式：立即执行 Doze 白名单与后台桶清理"
    sh "$TOOLBOX" run_doze_clean ;;
  *)
    echo "🔒 快捷按钮已锁定（防误触关闭充电上限）"
    echo "💡 可在 WebUI 中改为「一键清运存」「临时充满」或「Doze 清理」。" ;;
esac
echo "--------------------------------------------"
sh "$TOOLBOX" summary
echo "============================================"
