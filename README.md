# ImmortalWrt 自定义构建

通过 GitHub Actions 维护两台设备的固件、MaoFan 主题 apk 和带 981 FT 补丁的 hostapd apk：

- N60 Pro（`netcore_n60-pro`）：完整自定义包 + 第三方 nikki 源
- Xiaomi AX3000T（`xiaomi_mi-router-ax3000t`）：子 mesh 节点，仅官方源并加入 MaoFan

MaoFan apk、hostapd apk 和固件打包拆成三套工作流；hostapd apk 也可在固件构建时自动补构建。

## 工作流

### `.github/workflows/build-apks.yml`（编译 apk）

1. 每天北京时间 03:29 定时检查或手动触发，取上游 `huladabang/luci-theme-maofan` 最新 release。
2. 如果仓库里还没有对应 tag/release（如 `maofan-v1.3.6`），自动打 tag。
3. 自动选择最新已发布 SDK 的 ImmortalWrt 版本（目前 25.12.3 尚未打包出 SDK 时会自动用 25.12.2），SDK 文件名从下载站 `sha256sums` 动态解析并校验 sha256。
4. 编译 4 个 apk：
   - `luci-theme-maofan`
   - `luci-app-maofan`
   - `maofan-data`
   - `maofan-stun`
5. 发布 apk release：tag 为 `maofan-v<MaoFan版本>`，说明中记录本次编译使用的 ImmortalWrt SDK 版本，包含 4 个 apk + `SHA256SUMS.txt`。

手动触发可指定 MaoFan 版本、ImmortalWrt SDK 版本和 `force`。

### `.github/workflows/build-hostapd.yml`（编译 hostapd apk）

1. 仅手动触发（`workflow_dispatch`），可指定 ImmortalWrt 版本（默认 `25.12.3`）和 `force`；固件工作流也会在缺少对应 hostapd release 时调用。
2. 从 `immortalwrt/immortalwrt` 对应版本 tag（如 `v25.12.3`）拉取 `package/network/services/hostapd` 整个目录。
3. 放入仓库中的 981 FT 补丁（原样不改），并把 `PKG_RELEASE` 从 11 改为 12。
4. 使用对应版本 SDK，通过 `scripts/build-hostapd-apks.sh` 安装基础 feed 依赖并编译：
   - `wpad-openssl`
   - `hostapd-common`
5. 发布独立 release：tag 为 `hostapd-<ImmortalWrt版本>-r12`，包含两个 apk 和 `SHA256SUMS.txt`；已存在则跳过，`force` 时重建。

### `.github/workflows/build-firmware.yml`（打包固件）

1. 每天北京时间 04:43 定时检查、手动触发，或 apk 工作流完成后自动触发；手动触发始终重新打包，自动触发按组合去重。
2. 从 `immortalwrt/immortalwrt` 稳定 tag 中取最新版本（如 `25.12.3`）。
3. **就绪检查与单步回退**：确认下载站 `downloads.immortalwrt.org/releases/<ver>/targets/mediatek/filogic/` 已完整发布：
   - ImageBuilder 压缩包
   - target `packages/packages.adb`
   - `profiles.json` 且包含 N60 Pro / AX3000T
   - aarch64_cortex-a53 的 base / luci / packages / routing / telephony feed
   - kmods 对应内核版本的 `packages.adb`
   - 如果最新版本未完成，只回退到紧邻的上一个稳定版（例如 `25.12.3` 未完成时使用 `25.12.2`）；两个版本都未就绪才跳过
4. 从本仓库 `maofan-v*` release 中按版本号取最大的 release 下载 4 个 apk。
5. 检查对应版本的 hostapd release `hostapd-<ImmortalWrt版本>-r12`：
   - 已存在则直接使用。
   - 不存在则先在本次流程中调用 hostapd 工作流直接编译并发布，再继续后续步骤。
   - 下载 2 个 hostapd apk（`wpad-openssl`、`hostapd-common`）。
6. 从下载站 `sha256sums` 动态解析 ImageBuilder 文件名并校验 sha256，然后打包 N60 Pro 和 AX3000T。
   - 本地 apk 目录同时放入 MaoFan 和 hostapd apk，并清理旧的 `wpad-openssl` / `hostapd-common` 文件。
   - 打包后断言两台 manifest 中 `wpad-openssl` 与 `hostapd-common` 均为 `2025.08.26~ca266cc2-r12`。
7. 发布固件 release：tag 格式为 `<ImmortalWrt版本>-<北京时间日期YYYYMMDD>-<序号>`（如 `25.12.2-20261231-1`，同一天多次发布依次 `-2`、`-3`），标题为 `ImmortalWrt <版本> + MaoFan <版本> (<日期> #<序号>)`，只包含两台设备的 sysupgrade 固件、manifest 和 `SHA256SUMS.txt`；说明中记录 `firmware config` hash。

构建判断：
- 自动触发（`schedule` / `workflow_run`）：按四元组精确匹配 release 说明整行并分页检查全部 release：
  - `ImmortalWrt` 版本
  - `MaoFan apk` 版本
  - `hostapd apk` tag
  - `firmware config` hash（`configs/`、`files/`、`scripts/build-images.sh`）
  已存在相同组合就跳过整个流程；出现新 MaoFan apk、新 hostapd apk、新 ImmortalWrt 版本或固件配置变化时自动构建。
- 手动触发（`workflow_dispatch`）：不做组合去重，始终重新打包并生成当天下一个序号的新 release，相当于显式重建入口。
- 指定 ImmortalWrt 版本未完成时只回退到它的上一个稳定版（不会使用更新版本）。

固件 tag 只在真正发布 release 时创建，构建失败不会留下空 tag。

## 目录结构

```text
.
├── .github/workflows/
│   ├── build-apks.yml
│   ├── build-hostapd.yml
│   └── build-firmware.yml
├── configs/
│   ├── n60pro.conf
│   └── ax3000t.conf
├── files/
│   └── etc/
│       └── uci-defaults/
│           └── 99-disable-usteer
├── patches/
│   └── hostapd/
│       └── 981-FT-answer-a-repeated-FT-authentication-request-with-.patch
├── scripts/
│   ├── build-apks.sh
│   ├── build-hostapd-apks.sh
│   ├── build-images.sh
│   ├── check-immortalwrt-ready.sh
│   ├── get-immortalwrt-artifact.sh
│   ├── resolve-immortalwrt-ready-version.sh
│   ├── resolve-immortalwrt-sdk-version.sh
│   ├── resolve-immortalwrt-version.sh
│   └── resolve-maofan-version.sh
└── README.md
```

`local/` 目录用于本地离线备份和构建产物，已在 `.gitignore` 中忽略，不会提交到 Git。

## 配置说明

`configs/*.conf` 是可直接被 shell `source` 的配置文件：

- `PROFILE`：ImageBuilder 设备 profile
- `PACKAGES`：额外安装的软件包列表
- `DISABLED_SERVICES`：由 ImageBuilder 在打包阶段禁用开机启动的服务（当前为 `usteer`）
- `EXTRA_REPO_URLS`：追加的第三方软件源
- `EXTRA_REPO_KEYS`：第三方软件源公钥下载地址
- `IMMORTALWRT_VERSION`：默认 `25.12.2`，实际打包时由工作流按就绪版本覆盖
- N60 Pro 包含 `usteer` + `luci-app-usteer` + `luci-i18n-usteer-zh-cn` 漫游引导组件；AX3000T 只包含 `usteer` 本体；两台固件默认禁用 usteer 服务（ImageBuilder `DISABLED_SERVICES="usteer"` + `files/etc/uci-defaults/99-disable-usteer` 设置 `enabled=0`，保留包和 LuCI 界面）
- 两台设备均显式包含 `wpad-openssl` 和 `hostapd-common`，使用带 981 补丁的本地 r12 apk
- 需要临时启用 usteer 时在设备上执行：

```sh
uci set usteer.@usteer[0].enabled='1'
uci commit usteer
/etc/init.d/usteer enable
/etc/init.d/usteer start
```

修改配置、包列表或打包脚本后，可直接手动触发 `Build firmware` 重新发布固件；自动触发则依赖 `firmware config` hash 变化来识别新组合。
