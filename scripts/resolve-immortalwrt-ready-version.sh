#!/usr/bin/env bash
# 解析最新一个已在下载站完整发布的 ImmortalWrt 稳定版
# 如果最新 tag 尚未打包完成，自动回退到上一个已完成的版本
# 可选参数：优先尝试的起始版本（未完成时仍会继续回退）
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REQUESTED="${1:-}"
REQUESTED="${REQUESTED#v}"
REPO_URL="${IMMORTALWRT_GIT_URL:-https://github.com/immortalwrt/immortalwrt.git}"

mapfile -t versions < <(git ls-remote --tags --refs "$REPO_URL" 'refs/tags/v*' \
  | awk '{sub("refs/tags/", "", $2); print $2}' \
  | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
  | sed 's/^v//' \
  | sort -Vr)

if [ "${#versions[@]}" -eq 0 ]; then
  echo "无法获取 ImmortalWrt 版本列表" >&2
  exit 1
fi

candidates=()
if [ -n "$REQUESTED" ]; then
  candidates+=("$REQUESTED")
  for v in "${versions[@]}"; do
    [ "$v" = "$REQUESTED" ] || candidates+=("$v")
  done
else
  candidates=("${versions[@]}")
fi

for v in "${candidates[@]}"; do
  echo "== 检查 ImmortalWrt ${v} ==" >&2
  if output="$("$SCRIPT_DIR/check-immortalwrt-ready.sh" "$v" 2>&1)"; then
    printf '%s\n' "$output" >&2
    printf '%s\n' "$v"
    exit 0
  else
    printf '%s\n' "$output" >&2
    echo "ImmortalWrt ${v} 尚未打包完成，尝试上一个版本" >&2
  fi
done

echo "没有已完成的 ImmortalWrt 版本可用" >&2
exit 1
