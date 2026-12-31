#!/usr/bin/env bash
# 解析最新一个 SDK 已发布的 ImmortalWrt 稳定版（避免使用尚未打包完成的版本）
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_URL="${DOWNLOADS_BASE:-https://downloads.immortalwrt.org}"
REPO_URL="${IMMORTALWRT_GIT_URL:-https://github.com/immortalwrt/immortalwrt.git}"

while read -r version; do
  [ -n "$version" ] || continue
  if artifact="$("$SCRIPT_DIR/get-immortalwrt-artifact.sh" "$version" sdk 2>/dev/null)"; then
    read -r sdk_file _ <<< "$artifact"
    sdk_url="${BASE_URL}/releases/${version}/targets/mediatek/filogic/${sdk_file}"
    code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 20 -I "$sdk_url" || true)"
    if [ "$code" = "200" ]; then
      printf '%s\n' "$version"
      exit 0
    fi
  fi
done < <(git ls-remote --tags --refs "$REPO_URL" 'refs/tags/v*' \
  | awk '{sub("refs/tags/", "", $2); print $2}' \
  | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
  | sed 's/^v//' \
  | sort -Vr)

echo "找不到可用的 ImmortalWrt SDK" >&2
exit 1
