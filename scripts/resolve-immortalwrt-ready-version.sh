#!/usr/bin/env bash
# 解析最新一个已在下载站完整发布的 ImmortalWrt 稳定版
# 如果最新 tag 尚未打包完成，只回退到紧邻的上一个稳定版
# 可选参数：优先尝试的起始版本（未完成时只回退到它的上一个稳定版，不会尝试更新版本）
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
  # 找到紧邻的、严格小于指定版本的上一个稳定版
  for v in "${versions[@]}"; do
    if [ "$v" != "$REQUESTED" ] \
      && [ "$(printf '%s\n%s\n' "$v" "$REQUESTED" | sort -V | head -n 1)" = "$v" ]; then
      candidates+=("$v")
      break
    fi
  done
else
  candidates+=("${versions[0]}")
  if [ "${#versions[@]}" -gt 1 ]; then
    candidates+=("${versions[1]}")
  fi
fi

for v in "${candidates[@]}"; do
  echo "== 检查 ImmortalWrt ${v} ==" >&2
  if output="$("$SCRIPT_DIR/check-immortalwrt-ready.sh" "$v" 2>&1)"; then
    printf '%s\n' "$output" >&2
    printf '%s\n' "$v"
    exit 0
  else
    printf '%s\n' "$output" >&2
    echo "ImmortalWrt ${v} 不可用" >&2
  fi
done

echo "没有已完成的 ImmortalWrt 版本可用" >&2
exit 1
