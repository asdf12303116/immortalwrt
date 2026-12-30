#!/usr/bin/env bash
# 解析 ImmortalWrt 最新稳定版 tag（不带 v 前缀）
set -euo pipefail

REPO_URL="${IMMORTALWRT_GIT_URL:-https://github.com/immortalwrt/immortalwrt.git}"

version="$(git ls-remote --tags --refs "$REPO_URL" 'refs/tags/v*' \
  | awk '{sub("refs/tags/", "", $2); print $2}' \
  | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
  | sed 's/^v//' \
  | sort -V \
  | tail -n 1)"

if [ -z "$version" ]; then
  echo "无法获取 ImmortalWrt 最新版本" >&2
  exit 1
fi
printf '%s\n' "$version"
