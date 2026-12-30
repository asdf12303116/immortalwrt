#!/usr/bin/env bash
# 解析上游 luci-theme-maofan 最新 release 版本号（去掉前缀 v）
set -euo pipefail

REPO="${MAOFAN_REPO:-huladabang/luci-theme-maofan}"
TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"

auth=()
if [ -n "$TOKEN" ]; then
  auth=(-H "Authorization: Bearer ${TOKEN}")
fi

tag="$(curl -fsSL "${auth[@]}" \
  -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/${REPO}/releases/latest" 2>/dev/null | jq -r '.tag_name // empty' || true)"

if [ -z "$tag" ]; then
  tag="$(git ls-remote --tags --refs "https://github.com/${REPO}.git" 'refs/tags/v*' \
    | awk '{sub("refs/tags/", "", $2); print $2}' \
    | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
    | sed 's/^v//' \
    | sort -V \
    | tail -n 1)"
fi

tag="${tag#v}"
if [ -z "$tag" ]; then
  echo "无法获取 MaoFan 上游版本" >&2
  exit 1
fi
printf '%s\n' "$tag"
