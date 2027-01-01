#!/usr/bin/env bash
# 使用 ImmortalWrt SDK 编译带 981 FT 补丁的 wpad-openssl / hostapd-common apk
# 依赖环境变量：
#   SDK_DIR           解压后的 ImmortalWrt SDK 目录
#   HOSTAPD_SRC_DIR   ImmortalWrt 对应版本的 hostapd 包目录
#   PATCH_FILE        981 FT 补丁文件
#   OUT_DIR           输出目录（默认 ./dist/hostapd-apks）
#   HOSTAPD_PKG_RELEASE 目标 PKG_RELEASE（默认 12）
set -euo pipefail

SDK_DIR="${SDK_DIR:?SDK_DIR is required}"
HOSTAPD_SRC_DIR="${HOSTAPD_SRC_DIR:?HOSTAPD_SRC_DIR is required}"
PATCH_FILE="${PATCH_FILE:?PATCH_FILE is required}"
OUT_DIR="${OUT_DIR:-$PWD/dist/hostapd-apks}"
HOSTAPD_PKG_RELEASE="${HOSTAPD_PKG_RELEASE:-12}"

SDK_DIR="$(cd "$SDK_DIR" && pwd)"
HOSTAPD_SRC_DIR="$(cd "$HOSTAPD_SRC_DIR" && pwd)"
PATCH_FILE="$(cd "$(dirname "$PATCH_FILE")" && pwd)/$(basename "$PATCH_FILE")"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

test -f "$HOSTAPD_SRC_DIR/Makefile"
test -f "$PATCH_FILE"

HOSTAPD_DIR="$SDK_DIR/package/network/services/hostapd"

# 将对应版本的 hostapd 包放入 SDK 的 package 目录
rm -rf "$HOSTAPD_DIR"
mkdir -p "$SDK_DIR/package/network/services"
cp -a "$HOSTAPD_SRC_DIR" "$HOSTAPD_DIR"

# 放入 981 补丁（保持原样）
mkdir -p "$HOSTAPD_DIR/patches"
cp -f "$PATCH_FILE" "$HOSTAPD_DIR/patches/$(basename "$PATCH_FILE")"

# 校验并提升 PKG_RELEASE，使产物版本高于官方源
if ! grep -qE '^PKG_RELEASE:=11$' "$HOSTAPD_DIR/Makefile"; then
  echo "hostapd Makefile 中未找到 PKG_RELEASE:=11" >&2
  grep -nE '^PKG_RELEASE' "$HOSTAPD_DIR/Makefile" >&2 || true
  exit 1
fi
sed -i "s/^PKG_RELEASE:=11$/PKG_RELEASE:=${HOSTAPD_PKG_RELEASE}/" "$HOSTAPD_DIR/Makefile"
grep -qE "^PKG_RELEASE:=${HOSTAPD_PKG_RELEASE}$" "$HOSTAPD_DIR/Makefile"

cd "$SDK_DIR"

# 拉取并安装 SDK 所需的基础依赖包（SDK 默认不带目标库的 staging 文件）
if [ ! -d feeds/base ]; then
  ./scripts/feeds update base
fi
./scripts/feeds install \
  libjson-c libubox libnl-tiny openssl ubus libmd ucode udebug

# 写入需要的包选择，关闭 ALL 以免编译 hostapd 的全部变体
cat > .config <<'EOF'
# CONFIG_ALL is not set
# CONFIG_ALL_NONSHARED is not set
# CONFIG_ALL_KMODS is not set
CONFIG_PACKAGE_wpad-openssl=y
CONFIG_PACKAGE_hostapd-common=y
CONFIG_PACKAGE_libjson-c=y
CONFIG_PACKAGE_libubox=y
CONFIG_PACKAGE_libblobmsg-json=y
CONFIG_PACKAGE_libnl-tiny=y
CONFIG_PACKAGE_libopenssl=y
CONFIG_PACKAGE_libopenssl-legacy=y
CONFIG_PACKAGE_libubus=y
CONFIG_PACKAGE_libmd=y
CONFIG_PACKAGE_ucode=y
CONFIG_PACKAGE_libucode=y
CONFIG_PACKAGE_ucode-mod-fs=y
CONFIG_PACKAGE_ucode-mod-nl80211=y
CONFIG_PACKAGE_ucode-mod-rtnl=y
CONFIG_PACKAGE_ucode-mod-ubus=y
CONFIG_PACKAGE_ucode-mod-uloop=y
CONFIG_PACKAGE_libudebug=y
EOF
make defconfig

echo "==> 编译 hostapd 依赖库"
for dep in libjson-c libubox libnl-tiny openssl ubus libmd ucode udebug; do
  echo "==> 编译依赖 $dep"
  make -j"$(nproc)" "package/feeds/base/$dep/compile" V=s
done

echo "==> 编译 wpad-openssl / hostapd-common"
make -j"$(nproc)" package/network/services/hostapd/compile V=s

# 收集编译产物
rm -f "$OUT_DIR"/*.apk
found=0
for pkg in wpad-openssl hostapd-common; do
  mapfile -t apks < <(find bin/packages -type f -name "${pkg}-*.apk" | sort)
  if [ "${#apks[@]}" -eq 0 ]; then
    echo "未找到 ${pkg} 的 apk 产物" >&2
    exit 1
  fi
  for apk in "${apks[@]}"; do
    case "$(basename "$apk")" in
      *2025.08.26~ca266cc2-r"${HOSTAPD_PKG_RELEASE}"*)
        ;;
      *)
        echo "apk 版本不符合预期 (r${HOSTAPD_PKG_RELEASE}): $apk" >&2
        exit 1
        ;;
    esac
  done
  cp -f "${apks[@]}" "$OUT_DIR"/
  found=1
done

if [ "$found" -ne 1 ]; then
  echo "没有生成任何 apk" >&2
  exit 1
fi

echo "==> apk 输出目录: $OUT_DIR"
ls -lh "$OUT_DIR"
