#!/usr/bin/env bash
# 在 macOS 上一键编译并打包未签名 IPA（需已安装 Xcode）。
# 用法：把本脚本放在仓库根目录，终端执行  bash build_ipa.sh
set -euo pipefail
cd "$(dirname "$0")"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "错误：iOS 应用只能在 macOS + Xcode 上编译，当前系统不支持。" >&2
  exit 1
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "错误：未找到 xcodebuild，请先安装 Xcode 并执行 sudo xcode-select -s /Applications/Xcode.app/Contents/Developer" >&2
  exit 1
fi

# 可选：从 project.yml 重新生成工程（需要 brew install xcodegen）
if [[ "${REGENERATE_PROJECT:-0}" == "1" ]] && command -v xcodegen >/dev/null 2>&1; then
  xcodegen generate
fi

echo "==> 检查 MFi-v3 凭据"
if [[ -f Reloc/Resources/MFi/certificate.p7b && -f Reloc/Resources/MFi/identity.pk8 ]]; then
  echo "    已找到 credential 文件"
else
  echo "    警告：缺少 Reloc/Resources/MFi/certificate.p7b 与 identity.pk8"
  echo "           IPA 仍可编译，但无法通过 iAP2/MFi-v3 鉴权，定位注入不会生效。"
fi

echo "==> 编译 Release (iphoneos, 不签名)"
# 仓库无 shared scheme，Xcode 16 不允许 -target 搭配 -derivedDataPath，
# 故显式指定产物目录。
xcodebuild build \
  -project Reloc.xcodeproj \
  -target Reloc \
  -configuration Release \
  -sdk iphoneos \
  SYMROOT="$PWD/build/Symroot" \
  OBJROOT="$PWD/build/Objroot" \
  CONFIGURATION_BUILD_DIR="$PWD/build/Products" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO

APP="$(find build -type d -name Reloc.app | head -1)"
[[ -n "$APP" && -d "$APP" ]] || { echo "错误：未生成 Reloc.app"; exit 1; }

echo "==> 打包 IPA"
rm -rf build/Payload && mkdir -p build/Payload
ditto "$APP" build/Payload/Reloc.app
(cd build && zip -qr Reloc.ipa Payload)

echo "==> 完成：$(pwd)/build/Reloc.ipa"
ls -lh build/Reloc.ipa
echo "    该包未签名，请用 AltStore / SideStore / Sideloadly / TrollStore 等自签后安装。"
