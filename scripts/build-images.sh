#!/usr/bin/env bash
# 使用本地 ImageBuilder 打包指定设备固件
# 依赖环境变量：
#   CONFIG_FILE        设备配置脚本（configs/*.conf）
#   IMAGEBUILDER_DIR   解压后的 ImageBuilder 目录
#   APK_DIR            编译好的 maofan apk 目录
#   HOSTAPD_APK_DIR    编译好的 hostapd apk 目录
#   FILES_DIR          注入固件的 rootfs 文件目录（默认仓库 files/）
#   OUT_DIR            固件输出目录
set -euo pipefail

CONFIG_FILE="${CONFIG_FILE:?CONFIG_FILE is required}"
IMAGEBUILDER_DIR="${IMAGEBUILDER_DIR:?IMAGEBUILDER_DIR is required}"
APK_DIR="${APK_DIR:?APK_DIR is required}"
HOSTAPD_APK_DIR="${HOSTAPD_APK_DIR:?HOSTAPD_APK_DIR is required}"
OUT_DIR="${OUT_DIR:?OUT_DIR is required}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FILES_DIR="${FILES_DIR:-$REPO_ROOT/files}"

# shellcheck source=/dev/null
source "$CONFIG_FILE"
DISABLED_SERVICES="${DISABLED_SERVICES:-}"

IMAGEBUILDER_DIR="$(cd "$IMAGEBUILDER_DIR" && pwd)"
APK_DIR="$(cd "$APK_DIR" && pwd)"
HOSTAPD_APK_DIR="$(cd "$HOSTAPD_APK_DIR" && pwd)"
FILES_DIR="$(cd "$FILES_DIR" && pwd)"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

shopt -s nullglob
apks=("$APK_DIR"/*.apk)
if [ "${#apks[@]}" -eq 0 ]; then
  echo "没有找到 apk: $APK_DIR" >&2
  exit 1
fi
hostapd_apks=("$HOSTAPD_APK_DIR"/*.apk)
if [ "${#hostapd_apks[@]}" -eq 0 ]; then
  echo "没有找到 hostapd apk: $HOSTAPD_APK_DIR" >&2
  exit 1
fi

mkdir -p "$IMAGEBUILDER_DIR/packages" "$IMAGEBUILDER_DIR/keys"

# 清理旧版本 MaoFan / hostapd apk，避免本地仓库同时存在多个版本
rm -f \
  "$IMAGEBUILDER_DIR"/packages/luci-theme-maofan-*.apk \
  "$IMAGEBUILDER_DIR"/packages/luci-app-maofan-*.apk \
  "$IMAGEBUILDER_DIR"/packages/maofan-data-*.apk \
  "$IMAGEBUILDER_DIR"/packages/maofan-stun-*.apk \
  "$IMAGEBUILDER_DIR"/packages/wpad-openssl-*.apk \
  "$IMAGEBUILDER_DIR"/packages/hostapd-common-*.apk
cp -f "${apks[@]}" "$IMAGEBUILDER_DIR/packages/"
for apk in "${hostapd_apks[@]}"; do
  base="$(basename "$apk")"
  # GitHub release 会把资产文件名中的 ~ 替换成 .，恢复为 apk 索引期望的文件名
  base="${base/2025.08.26.ca266cc2/2025.08.26~ca266cc2}"
  cp -f "$apk" "$IMAGEBUILDER_DIR/packages/$base"
done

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
make image PROFILE="$PROFILE" PACKAGES="$PACKAGES" FILES="$FILES_DIR" DISABLED_SERVICES="$DISABLED_SERVICES" BIN_DIR="$OUT_DIR"

if ! find "$OUT_DIR" -maxdepth 1 -type f -name '*sysupgrade*' -print -quit | grep -q .; then
  echo "未找到 sysupgrade 镜像输出: $OUT_DIR" >&2
  exit 1
fi

# 断言 manifest 中使用了带 981 补丁的 wpad-openssl / hostapd-common r12
mapfile -t manifests < <(find "$OUT_DIR" -maxdepth 1 -type f -name '*.manifest' | sort)
if [ "${#manifests[@]}" -eq 0 ]; then
  echo "未找到 manifest 输出: $OUT_DIR" >&2
  exit 1
fi
for manifest in "${manifests[@]}"; do
  if ! grep -qE '^wpad-openssl[[:space:]].*[[:space:]]2025\.08\.26~ca266cc2-r12([[:space:]]|$)' "$manifest"; then
    echo "manifest 中 wpad-openssl 不是 r12: $manifest" >&2
    grep -E 'wpad|hostapd' "$manifest" >&2 || true
    exit 1
  fi
  if ! grep -qE '^hostapd-common[[:space:]].*[[:space:]]2025\.08\.26~ca266cc2-r12([[:space:]]|$)' "$manifest"; then
    echo "manifest 中 hostapd-common 不是 r12: $manifest" >&2
    grep -E 'wpad|hostapd' "$manifest" >&2 || true
    exit 1
  fi
done

echo "==> 打包完成: $OUT_DIR"
ls -lh "$OUT_DIR"
