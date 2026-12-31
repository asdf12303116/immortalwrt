# ImmortalWrt 自定义构建

通过 GitHub Actions 维护两台设备的固件和 MaoFan 主题 apk：

- N60 Pro（`netcore_n60-pro`）：完整自定义包 + 第三方 nikki 源
- Xiaomi AX3000T（`xiaomi_mi-router-ax3000t`）：子 mesh 节点，仅官方源并加入 MaoFan

apk 编译和固件打包拆成两套独立工作流，各自检查上游更新。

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
5. 发布 apk release：4 个 apk + `SHA256SUMS.txt`。

手动触发可指定 MaoFan 版本、ImmortalWrt SDK 版本和 `force`。

### `.github/workflows/build-firmware.yml`（打包固件）

1. 每天北京时间 04:43 定时检查、手动触发，或 apk 工作流完成后自动触发。
2. 从 `immortalwrt/immortalwrt` 稳定 tag 中取最新版本（如 `25.12.3`）。
3. **就绪检查与单步回退**：确认下载站 `downloads.immortalwrt.org/releases/<ver>/targets/mediatek/filogic/` 已完整发布：
   - ImageBuilder 压缩包
   - target `packages/packages.adb`
   - `profiles.json` 且包含 N60 Pro / AX3000T
   - aarch64_cortex-a53 的 base / luci / packages / routing / telephony feed
   - kmods 对应内核版本的 `packages.adb`
   - 如果最新版本未完成，只回退到紧邻的上一个稳定版（例如 `25.12.3` 未完成时使用 `25.12.2`）；两个版本都未就绪才跳过
4. 从本仓库 `maofan-v*` release 中按版本号取最大的 release 下载 4 个 apk。
5. 从下载站 `sha256sums` 动态解析 ImageBuilder 文件名并校验 sha256，然后打包 N60 Pro 和 AX3000T。
6. 发布固件 release：`firmware-iwrt<ImmortalWrt版本>-maofan<MaoFan版本>`，只包含两台设备的 sysupgrade 固件、manifest 和 `SHA256SUMS.txt`。

手动触发可指定 ImmortalWrt 版本、MaoFan apk 版本和 `force`；指定版本未完成时只回退到它的上一个稳定版（不会使用更新版本）。

## 目录结构

```text
.
├── .github/workflows/
│   ├── build-apks.yml
│   └── build-firmware.yml
├── configs/
│   ├── n60pro.conf
│   └── ax3000t.conf
├── scripts/
│   ├── build-apks.sh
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
- `EXTRA_REPO_URLS`：追加的第三方软件源
- `EXTRA_REPO_KEYS`：第三方软件源公钥下载地址
- `IMMORTALWRT_VERSION`：默认 `25.12.2`，实际打包时由工作流按就绪版本覆盖
- 两台设备均包含 `usteer` + `luci-app-usteer` + `luci-i18n-usteer-zh-cn` 漫游引导组件

修改包列表后，在 Actions 页面手动触发 `Build firmware` 并勾选 `force` 即可重新发布固件。
