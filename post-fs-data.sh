#!/system/bin/sh
MODID="k50u_deep_custom"
for base in "/data/adb/modules/$MODID" "/data/adb/modules_update/$MODID"; do
  [ -d "$base/system" ] && chcon -R u:object_r:system_file:s0 "$base/system" 2>/dev/null
  [ -f "$base/system/product/etc/sysconfig/google.xml" ] && chcon u:object_r:system_file:s0 "$base/system/product/etc/sysconfig/google.xml" 2>/dev/null
done
