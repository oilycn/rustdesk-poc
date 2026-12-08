#!/bin/bash
# =============================================================================
# RustDesk（端口预测自构建版）首次运行修复脚本 —— 双击运行
#
# 这个包是在 GitHub Actions 上自构建的，没有苹果开发者签名。macOS 会因此
# 报“已损坏”或直接闪退（各部件签名不一致时 dyld 会拒绝加载）。
# 本脚本做三件事：
#   1. 去掉下载隔离标记（com.apple.quarantine）
#   2. 对整个 App 统一重新临时签名（codesign ad-hoc）
#   3. 打开 RustDesk
# 已处理过的 App 重复运行本脚本无害。
# =============================================================================

echo "=============================================================="
echo " RustDesk 首次运行修复"
echo " 正在做：去隔离标记 → 统一临时签名 → 打开应用"
echo "=============================================================="
echo

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

APP=""
if [ -d "$SCRIPT_DIR/RustDesk.app" ]; then
    APP="$SCRIPT_DIR/RustDesk.app"
elif [ -d "/Applications/RustDesk.app" ]; then
    APP="/Applications/RustDesk.app"
fi

if [ -z "$APP" ]; then
    echo "❌ 没找到 RustDesk.app。"
    echo "   请先把 RustDesk.app 拖到「应用程序」文件夹，再双击运行本脚本。"
    echo
    read -n 1 -s -r -p "按任意键关闭窗口…"
    exit 1
fi

echo "找到应用：$APP"
echo

echo "[1/3] 去掉隔离标记…"
xattr -dr com.apple.quarantine "$APP" 2>/dev/null

echo "[2/3] 统一临时签名…"
if codesign --force --deep --sign - "$APP"; then
    codesign --verify --deep "$APP" && echo "      签名验证通过。"
else
    echo "❌ 签名失败。可能是权限问题：请打开「终端」，对应用所在路径执行："
    echo "   sudo codesign --force --deep --sign - \"$APP\""
    echo "   完成后再双击打开 RustDesk。"
    echo
    read -n 1 -s -r -p "按任意键关闭窗口…"
    exit 1
fi

echo "[3/3] 打开 RustDesk…"
open "$APP"

echo
echo "=============================================================="
echo " ✅ 已打开。首次使用还差最后一步授权（系统强制，人人都要点）："
echo "    系统设置 → 隐私与安全性 →「屏幕录制」打开 RustDesk"
echo "                            →「辅助功能」打开 RustDesk"
echo "    授权后彻底退出 RustDesk 再重开一次即可。"
echo "    本版本零配置：打洞开关默认全开，不用改任何设置文件。"
echo "=============================================================="
echo
read -n 1 -s -r -p "按任意键关闭窗口…"
