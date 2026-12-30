#!/usr/bin/env bash
# 使用本地 ImageBuilder 打包指定设备固件
# 依赖环境变量：
#   CONFIG_FILE        设备配置脚本（configs/*.conf）
#   IMAGEBUILDER_DIR   解压后的 ImageBuilder 目录
#   APK_DIR            编译好的 maofan apk 目录
#   OUT_DIR            固件输出目录
set -euo pipefail

CONFIG_FILE="${CONFIG_FILE:?CONFIG_FILE is required}"
IMAGEBUILDER_DIR="${IMAGEBUILDER_DIR:?IMAGEBUILDER_DIR is required}"
APK_DIR="${APK_DIR:?APK_DIR is required}"
OUT_DIR="${OUT_DIR:?OUT_DIR is required}"

# shellcheck source=/dev/null
source "$CONFIG_FILE"

IMAGEBUILDER_DIR="$(cd "$IMAGEBUILDER_DIR" && pwd)"
APK_DIR="$(cd "$APK_DIR" && pwd)"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

shopt -s nullglob
apks=("$APK_DIR"/*.apk)
if [ "${#apks[@]}" -eq 0 ]; then
  echo "没有找到 apk: $APK_DIR" >&2
  exit 1
fi

mkdir -p "$IMAGEBUILDER_DIR/packages" "$IMAGEBUILDER_DIR/keys"

# 清理旧版本 MaoFan apk，避免本地仓库同时存在多个版本
rm -f \
  "$IMAGEBUILDER_DIR"/packages/luci-theme-maofan_*.apk \
  "$IMAGEBUILDER_DIR"/packages/luci-app-maofan_*.apk \
  "$IMAGEBUILDER_DIR"/packages/maofan-data_*.apk \
  "$IMAGEBUILDER_DIR"/packages/maofan-stun_*.apk
cp -f "${apks[@]}" "$IMAGEBUILDER_DIR/packages/"

# 追加配置中指定的第三方软件源
if [ "${#EXTRA_REPO_URLS[@]}" -gt 0 ]; then
  touch "$IMAGEBUILDER_DIR/repositories"
  for url in "${EXTRA_REPO_URLS[@]}"; do
    grep -qxF "$url" "$IMAGEBUILDER_DIR/repositories" || echo "$url" >> "$IMAGEBUILDER_DIR/repositories"
  done
fi

# 下载第三方软件源公钥
if [ "${#EXTRA_REPO_KEYS[@]}" -gt 0 ]; then
  for url in "${EXTRA_REPO_KEYS[@]}"; do
    key_file="$IMAGEBUILDER_DIR/keys/$(basename "$url")"
    if [ ! -s "$key_file" ]; then
      curl -fsSL --retry 3 "$url" -o "$key_file"
    fi
  done
fi

cd "$IMAGEBUILDER_DIR"

echo "==> 开始打包 ${DEVICE_NAME} (PROFILE=${PROFILE}, ImmortalWrt ${IMMORTALWRT_VERSION})"
make image PROFILE="$PROFILE" PACKAGES="$PACKAGES" BIN_DIR="$OUT_DIR"

if ! find "$OUT_DIR" -maxdepth 1 -type f -name '*sysupgrade*' -print -quit | grep -q .; then
  echo "未找到 sysupgrade 镜像输出: $OUT_DIR" >&2
  exit 1
fi

echo "==> 打包完成: $OUT_DIR"
ls -lh "$OUT_DIR"
