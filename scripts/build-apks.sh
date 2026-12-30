#!/usr/bin/env bash
# 使用 ImmortalWrt SDK 从上游源码编译 MaoFan apk 包
# 依赖环境变量：
#   SDK_DIR      解压后的 ImmortalWrt SDK 目录
#   MAOFAN_SRC   上游 luci-theme-maofan 仓库目录
#   OUT_DIR      输出目录（默认 ./dist/apks）
set -euo pipefail

SDK_DIR="${SDK_DIR:?SDK_DIR is required}"
MAOFAN_SRC="${MAOFAN_SRC:?MAOFAN_SRC is required}"
OUT_DIR="${OUT_DIR:-$PWD/dist/apks}"

SDK_DIR="$(cd "$SDK_DIR" && pwd)"
MAOFAN_SRC="$(cd "$MAOFAN_SRC" && pwd)"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

MAOFAN_PACKAGES=(
  maofan-data
  luci-app-maofan
  luci-theme-maofan
  maofan-stun
)

# 将上游包放入 SDK 的 package 目录
rm -rf "$SDK_DIR/package/maofan"
mkdir -p "$SDK_DIR/package/maofan"
cp -a "$MAOFAN_SRC/packages/." "$SDK_DIR/package/maofan/"

cd "$SDK_DIR"

# 写入本次需要编译的包配置（只编译目标包，不编译整个固件）
cat > .config <<'EOF'
CONFIG_PACKAGE_maofan-data=m
CONFIG_PACKAGE_luci-app-maofan=m
CONFIG_PACKAGE_luci-theme-maofan=m
CONFIG_PACKAGE_maofan-stun=m
EOF

make defconfig

for pkg in "${MAOFAN_PACKAGES[@]}"; do
  echo "==> 编译 $pkg"
  make "package/maofan/$pkg/compile" V=s
done

# 收集编译产物
rm -f "$OUT_DIR"/*.apk
found=0
for pkg in "${MAOFAN_PACKAGES[@]}"; do
  mapfile -t apks < <(find bin/packages -type f -name "${pkg}-*.apk" | sort)
  if [ "${#apks[@]}" -eq 0 ]; then
    echo "未找到 ${pkg} 的 apk 产物" >&2
    exit 1
  fi
  # 同版本可能同时存在多个架构/版本文件，取全部（通常每个包只有一个）
  cp -f "${apks[@]}" "$OUT_DIR"/
  found=1
done

if [ "$found" -ne 1 ]; then
  echo "没有生成任何 apk" >&2
  exit 1
fi

echo "==> apk 输出目录: $OUT_DIR"
ls -lh "$OUT_DIR"
