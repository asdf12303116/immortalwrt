# ImmortalWrt 自定义构建

通过 GitHub Actions 自动从上游 [luci-theme-maofan](https://github.com/huladabang/luci-theme-maofan) 编译 MaoFan apk，并用 ImmortalWrt 25.12.2 ImageBuilder 打包两台设备的固件：

- N60 Pro（`netcore_n60-pro`）：保留完整自定义包和第三方 nikki 源
- Xiaomi AX3000T（`xiaomi_mi-router-ax3000t`）：子 mesh 节点，仅使用官方源并加入 MaoFan

## 工作流

`.github/workflows/release.yml`：

1. 定时（每 6 小时）或手动触发，检查上游最新 release/tag。
2. 如果当前仓库还没有该版本对应的 tag/release，则自动创建 tag（如 `v1.3.6`）。
3. 下载 ImmortalWrt 25.12.2 SDK 编译 4 个 apk：
   - `luci-theme-maofan`
   - `luci-app-maofan`
   - `maofan-data`
   - `maofan-stun`
4. 下载 ImmortalWrt 25.12.2 ImageBuilder，把 apk 放入本地仓库后分别打包 N60 Pro 和 AX3000T。
5. 创建 GitHub Release，上传 apk、两台设备的固件、manifest 和 `SHA256SUMS.txt`。

手动触发时可在 Actions 页面指定 MaoFan 版本或勾选强制重新构建。

## 目录结构

```text
.
├── .github/workflows/release.yml
├── configs/
│   ├── n60pro.conf
│   └── ax3000t.conf
├── scripts/
│   ├── build-apks.sh
│   └── build-images.sh
└── README.md
```

`local/` 目录用于存放本地离线备份和构建产物，已在 `.gitignore` 中忽略，不会提交到 Git。

## 配置说明

`configs/*.conf` 是可直接被 shell `source` 的配置文件：

- `PROFILE`：ImageBuilder 设备 profile
- `PACKAGES`：额外安装的软件包列表
- `EXTRA_REPO_URLS`：追加的第三方软件源
- `EXTRA_REPO_KEYS`：第三方软件源公钥下载地址

修改包列表后，在 Actions 页面手动触发并勾选 `force` 即可重新发布当前版本。
