#!/bin/sh
# K50U 深度定制 v4.1.1 综合自检与脱敏红线回归测试
set -u
cd "$(dirname "$0")/.." || exit 1

fail=0
pass() { echo "✅ $1"; }
err() { echo "❌ $1"; fail=1; }

# 1. Shell 语法检查与零 CRLF 校验
for f in customize.sh post-fs-data.sh service.sh action.sh uninstall.sh scripts/charge_lib.sh scripts/deep_opt.sh scripts/toolbox.sh tests/test_k50u_chgd.sh tests/test_tz_export.sh; do
  [ -f "$f" ] || { err "缺失文件: $f"; continue; }
  if sh -n "$f"; then
    pass "sh -n $f"
  else
    err "语法错误: $f"
  fi
  if grep -q "$(printf '\r')" "$f"; then
    err "检测到 CRLF 换行符: $f"
  fi
done

# 2. 架构红线校验
if [ -d "system/media" ]; then
  err "红线违规: system/media 目录不得存在（必须走 system/product/media）"
else
  pass "system/media 目录检查通过"
fi

if grep -rn "advanced_visual_release=3" . --exclude-dir=.git --exclude-dir=.github --exclude-dir=tests; then
  err "红线违规: 检测到视觉档位降级"
else
  pass "视觉档位红线检查通过"
fi

if grep -q "k50u_export_tz" service.sh; then
  pass "service.sh 包含 musl TZ 导出"
else
  err "service.sh 缺少 k50u_export_tz"
fi

# 3. 开源脱敏红线校验（杜绝个人 Token / UUID / 私有包名 / 伪装属性泄露）
for pat in "online_preset_client_token" "online_preset_client_id" "bf0ccd791d6c79d8" "3ee2dfdc-0468" "30e88023-1be7-4c99" "com\.deepseek\.harness" "STOCK_VB" "oh_my_keymint" "box_for_root" "hma_oss_zygisk" "20-props-guard" "AQ\.Ab8"; do
  if grep -rnE "$pat" . --exclude-dir=.git --exclude-dir=.github --exclude-dir=tests; then
    err "脱敏红线命中敏感字段: $pat"
  fi
done
pass "开源脱敏红线扫描通过"

# 4. 校验 HyperLight 预设 JSON 与 update.json / module.prop 版本一致性
if command -v python3 >/dev/null 2>&1; then
  python3 - <<'PY' || fail=1
import json
with open("presets/hyperlight-crystal-clear.json", "r", encoding="utf-8") as f:
    d = json.load(f)
assert d.get("name") == "清透水晶", "preset name mismatch"
assert isinstance(d.get("params"), dict) and len(d["params"]) == 51, f"expected 51 params, got {len(d.get('params', {}))}"
comp = d.get("recommendedCompanionSettings", {})
assert comp.get("gesture_line_material") == "none", "gesture_line_material companion setting missing"
with open("update.json", "r", encoding="utf-8") as f:
    u = json.load(f)
assert u.get("version") and u.get("zipUrl"), "update.json missing fields"
mp = {}
with open("module.prop", "r", encoding="utf-8") as f:
    for line in f:
        if "=" in line:
            k, v = line.strip().split("=", 1)
            mp[k] = v
assert u["version"] == mp["version"], f"version mismatch: {u['version']} vs {mp['version']}"
assert str(u["versionCode"]) == mp["versionCode"], f"versionCode mismatch: {u['versionCode']} vs {mp['versionCode']}"
print("✅ presets/hyperlight-crystal-clear.json (51 params + companion) & update.json/module.prop 校验通过")
PY
fi

# 5. deep_opt.sh v4.1.2 特性与幂等性测试
for _tag in '^SurfaceFlinger:W$' '^HWUI:W$' '^backgroundBlur:W$' '^InputMethodService:F$'; do
  if grep -q "$_tag" scripts/deep_opt.sh; then
    pass "deep_opt.sh 包含 ${_tag} 降噪"
  else
    err "deep_opt.sh 缺少 ${_tag} 降噪"
  fi
done

if grep -q 'sleep 25' scripts/deep_opt.sh && grep -q 'sleep 90' scripts/deep_opt.sh; then
  pass "deep_opt.sh 包含二段式 Doze 补刀 (25s + 90s)"
else
  err "deep_opt.sh 缺少二段式 Doze 补刀"
fi

TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
out=$(K50U_CONF_DIR="$TMP" sh scripts/deep_opt.sh apply_zram keep)
case "$out" in
  OK:*) pass "deep_opt.sh apply_zram keep 返回正常" ;;
  *) err "deep_opt.sh apply_zram keep 异常: $out" ;;
esac

out_sync=$(IOSEMOJI_CFG_PATH="$TMP/nonexistent.xml" sh scripts/deep_opt.sh sync_iosemoji)
case "$out_sync" in
  SKIP:*) pass "deep_opt.sh sync_iosemoji 未安装时安全跳过" ;;
  *) err "deep_opt.sh sync_iosemoji 未安装分支异常: $out_sync" ;;
esac

if K50U_CONF_DIR="$TMP" sh scripts/deep_opt.sh apply_zram invalid_val >/dev/null 2>&1; then
  err "deep_opt.sh 未拒绝非法 ZRAM 参数"
else
  pass "deep_opt.sh 正确拒绝非法 ZRAM 参数"
fi

# 6. Android mksh 32 位算术防溢出与 /proc/* 读取防截断回归
if grep -q 'read_zram_mb()' scripts/toolbox.sh && ! grep -q '((.*zram.*1048576))' scripts/toolbox.sh && ! grep -q '((_zb / 1048576))' scripts/toolbox.sh; then
  pass "toolbox.sh 已改用 read_zram_mb() (awk) 规避 mksh 32 位溢出"
else
  err "toolbox.sh 仍存在 mksh 32 位 ZRAM 除法溢出风险"
fi

if grep -q '/proc/\*)' scripts/charge_lib.sh; then
  pass "charge_lib.sh read_num 已针对 /proc/* 做整缓冲读取防截断"
else
  err "charge_lib.sh read_num 缺少 /proc/* 防截断分支"
fi

if [ "$fail" -eq 0 ]; then
  echo "🎉 K50U 深度定制综合回归与脱敏审计全部通过"
else
  echo "❌ 存在失败项，请检查上方输出"
fi
exit "$fail"
