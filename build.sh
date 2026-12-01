#!/bin/bash
# XYAutoShip 一键编译脚本
# 在有 Theos 的机器上执行：Mac（需 iOS SDK）、Linux、或越狱 iPhone 本地
set -e

cd "$(dirname "$0")"

if [ -z "$THEOS" ]; then
  echo "[!] 未检测到 THEOS 环境变量，尝试常见路径..."
  for p in /opt/theos "$HOME/theos" /usr/local/theos /var/theos; do
    if [ -d "$p" ]; then export THEOS="$p"; echo "[+] THEOS=$THEOS"; break; fi
  done
fi

if [ -z "$THEOS" ] || [ ! -f "$THEOS/makefiles/common.mk" ]; then
  echo "[x] 找不到 Theos。请先安装："
  echo "    git clone --recursive https://github.com/theos/theos.git /opt/theos"
  echo "    export THEOS=/opt/theos"
  echo "    # Mac 还需: 把 iPhoneOS.sdk 放到 \$THEOS/sdks/"
  exit 1
fi

echo "[*] 清理旧产物"
make clean 2>/dev/null || true

echo "[*] 编译 tweak"
make package

echo "[✓] 完成，deb 在 packages/ 目录："
ls -lh packages/*.deb
