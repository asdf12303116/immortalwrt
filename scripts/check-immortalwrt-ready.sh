#!/usr/bin/env bash
# 检查指定 ImmortalWrt 版本在下载站上的 target 产物是否已完整发布
set -euo pipefail

VERSION="${1:?用法: $0 <ImmortalWrt版本>}"
BASE_URL="${DOWNLOADS_BASE:-https://downloads.immortalwrt.org}"
TARGET="mediatek/filogic"
ARCH="aarch64_cortex-a53"
REL_URL="${BASE_URL}/releases/${VERSION}"

missing=0

check_url() {
  local label="$1"
  local url="$2"
  local code
  code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 25 -I "$url" || true)"
  if [ "$code" = "200" ]; then
    echo "OK   ${label}"
  else
    echo "MISS ${label} (HTTP ${code:-error})"
    missing=1
  fi
}

check_url "ImageBuilder" "${REL_URL}/targets/${TARGET}/immortalwrt-imagebuilder-${VERSION}-mediatek-filogic.Linux-x86_64.tar.zst"
check_url "target packages" "${REL_URL}/targets/${TARGET}/packages/packages.adb"
check_url "target sha256sums" "${REL_URL}/targets/${TARGET}/sha256sums"

for feed in base luci packages routing telephony; do
  check_url "feed ${feed}" "${REL_URL}/packages/${ARCH}/${feed}/packages.adb"
done

profiles_url="${REL_URL}/targets/${TARGET}/profiles.json"
profiles_json="$(curl -fsSL --max-time 25 "$profiles_url" 2>/dev/null || true)"
if [ -n "$profiles_json" ] \
  && printf '%s' "$profiles_json" | grep -q '"netcore_n60-pro"' \
  && printf '%s' "$profiles_json" | grep -q '"xiaomi_mi-router-ax3000t"'; then
  echo "OK   profiles.json（包含 N60 Pro / AX3000T）"
else
  echo "MISS profiles.json 或缺少目标设备 profile"
  missing=1
fi

kmods_html="$(curl -fsSL --max-time 25 "${REL_URL}/targets/${TARGET}/kmods/" 2>/dev/null || true)"
kmods_dirs="$(printf '%s' "$kmods_html" \
  | grep -oE 'href="[0-9][^"/]*/"' \
  | sed 's/^href="//; s/"$//' \
  | sort -u || true)"

if [ -z "$kmods_dirs" ]; then
  echo "MISS kmods 目录为空"
  missing=1
else
  for d in $kmods_dirs; do
    check_url "kmods ${d}" "${REL_URL}/targets/${TARGET}/kmods/${d}packages.adb"
  done
fi

if [ "$missing" -ne 0 ]; then
  echo "ImmortalWrt ${VERSION} 尚未打包完成"
  exit 1
fi

echo "ImmortalWrt ${VERSION} 已就绪"
