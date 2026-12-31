#!/usr/bin/env bash
# 从下载站 sha256sums 解析指定版本 SDK / ImageBuilder 的文件名与 sha256
# 用法: get-immortalwrt-artifact.sh <version> <sdk|imagebuilder>
# 输出: <filename> <sha256>
set -euo pipefail

VERSION="${1:?用法: $0 <ImmortalWrt版本> <sdk|imagebuilder>}"
KIND="${2:?用法: $0 <ImmortalWrt版本> <sdk|imagebuilder>}"
BASE_URL="${DOWNLOADS_BASE:-https://downloads.immortalwrt.org}"
SUMS_URL="${BASE_URL}/releases/${VERSION}/targets/mediatek/filogic/sha256sums"

SUMS="$(curl -fsSL --retry 3 --max-time 30 "$SUMS_URL")"

case "$KIND" in
  sdk)
    pattern="immortalwrt-sdk-${VERSION}-mediatek-filogic_gcc-[^ ]*_musl\\.Linux-x86_64\\.tar\\.zst"
    ;;
  imagebuilder)
    pattern="immortalwrt-imagebuilder-${VERSION}-mediatek-filogic\\.Linux-x86_64\\.tar\\.zst"
    ;;
  *)
    echo "未知 artifact 类型: ${KIND}" >&2
    exit 1
    ;;
esac

line="$(printf '%s\n' "$SUMS" | grep -E "${pattern}\$" | head -n 1 || true)"
if [ -z "$line" ]; then
  echo "sha256sums 中未找到 ${KIND} (${VERSION})" >&2
  exit 1
fi

read -r hash file _ <<< "$line"
file="${file#\*}"
printf '%s %s\n' "$file" "$hash"
