#!/bin/sh
# iPhone 16.3.1 / Dopamine rootless 环境痕迹盘点
# 在手机 SSH 里以 root 运行：sh jb_shell_check.sh
# 注意：这是 root 全局视角的清单，不等于游戏沙盒一定能看到所有项。

echo "== identity / kernel =="
id
uname -a

echo "== rootless / jailbreak paths =="
for p in \
  /var/jb /var/jb/.procursus_strapped /var/jb/Applications/Sileo.app \
  /var/jb/usr/bin/sileo /var/jb/usr/lib/ellekit /var/jb/usr/lib/TweakInject.dylib \
  /var/jb/usr/lib/libsubstitute.dylib /var/jb/usr/lib/libhooker.dylib \
  /var/jb/usr/sbin/sshd /var/jb/usr/bin/bash /var/jb/bin/bash \
  /usr/sbin/sshd /bin/bash /usr/lib/libsubstrate.dylib /usr/lib/TweakInject.dylib \
  /var/binpack /var/mobile/Library/Preferences/com.opa334.trollstore.plist; do
  [ -e "$p" ] && echo "EXISTS $p"
done

echo "== suspicious env =="
env | grep -Ei 'DYLD|FRIDA|JB|TROLL|SUBSTRATE|THEOS' || true

echo "== trollstore / tweak / frida processes =="
ps aux 2>/dev/null | grep -Ei 'frida|gum-js|trollstore|Sileo|sshd|ElleKit|Substitute' | grep -v grep || true

echo "== trollstore app location =="
find /private/var/containers/Bundle/Application -maxdepth 3 -iname 'TrollStore*.app' 2>/dev/null || true

echo "== tweak injection directories =="
ls -ld /var/jb/usr/lib/TweakInject /var/jb/Library/MobileSubstrate/DynamicLibraries /var/jb/usr/lib/ellekit 2>/dev/null || true
