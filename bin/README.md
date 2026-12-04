# bin/

存放常用命令行工具与网络组件的预编译二进制文件及更新脚本。每个架构目录同时提供**原版（非 UPX）**与 **`-upx` 压缩版**，默认打包为 `.tar.gz`（保留 `+x` 权限、支持 BusyBox 流式解压，且使 `xray` 原版也低于 jsDelivr 20 MB 限制），并以 `manifest.json` 作为唯一清单源（SSOT）。

## 目录与命名规范

按 `<tool>/<os>-<arch>/` 组织；`xray.tar.gz` 与 `xray-upx.tar.gz` 解压后内部可执行文件名统一为 `xray`（`naive` 同理）：

```text
bin/
├── xray/
│   ├── update.sh           # 从 XTLS/Xray-core 拉取并生成原版与 -upx 版
│   ├── manifest.json       # 唯一清单（版本、架构、format、tar.gz 与包内 inner_* 校验值）
│   └── linux-{amd64,arm64,armv7,armv5}/
│       ├── xray.tar.gz     # 原版（非 UPX，~13-15 MB，可走 jsDelivr）
│       └── xray-upx.tar.gz # UPX 压缩版（~8-14 MB，适配路由器 Flash）
└── naive/
    ├── update.sh
    ├── manifest.json
    └── linux-{amd64,arm64,armv7,armv5}/
        ├── naive.tar.gz    # 原版（非 UPX，~4-5 MB）
        └── naive-upx.tar.gz# UPX 压缩版（~3.8-4.7 MB）
```

## 分架构 UPX 策略

| 架构 | UPX 策略 | 说明 |
| :--- | :--- | :--- |
| `linux-amd64` / `linux-arm64` | `upx-5.0.2`（或 `upx`）`-9` | Merlin ARM64/ARMv8 与服务器推荐，毫秒级启动、内存占用低 |
| `linux-armv7` | `upx-5.0.2`（或 `upx`）`-9 --lzma` | 32 位 ARMv7 路由器，LZMA 压缩率更高 |
| `linux-armv5` | `upx-4.2.4` `-9 --lzma` | 锁定 4.2.4 以保证老内核 ARMv5 的 LZMA 解压 stub 正常 |
| `darwin-*`（如后续扩展） | 仅产出原版，自动跳过 UPX | 避免破坏 macOS Mach-O 签名 |

## 更新方式

```bash
# 默认：更新全部 4 个 Linux 架构，打包为 .tar.gz（同时产出原版与 -upx 版）
./bin/naive/update.sh
./bin/xray/update.sh

# 如需直接存放未打包的裸二进制，传 ARCHIVE_BIN=0
ARCHIVE_BIN=0 ./bin/xray/update.sh

# 如需更高压缩率可指定 UPX_LEVEL=--best；CI 发布前推荐 REQUIRE_UPX=1
REQUIRE_UPX=1 ./bin/naive/update.sh
```

## 当前包与体积

<!-- ASSETS_TABLE:START -->
### [`naive`](https://github.com/klzgrad/naiveproxy) ([v154.0.8037.49-5](https://github.com/klzgrad/naiveproxy/releases/tag/v154.0.8037.49-5))

更新于 `2026-12-04T01:57:55Z`

| 文件 | 变体 | 归档体积 | 解压后体积 | testingcf | fastly | jsDelivr | Raw |
| :--- | :--- | ---: | ---: | :---: | :---: | :---: | :---: |
| `linux-amd64/naive.tar.gz` | `raw` | 4.67 MiB | 11.93 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-amd64/naive.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-amd64/naive.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-amd64/naive.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/naive/linux-amd64/naive.tar.gz) |
| `linux-amd64/naive-upx.tar.gz` | `upx` (upx -9) | 4.33 MiB | 4.40 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-amd64/naive-upx.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-amd64/naive-upx.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-amd64/naive-upx.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/naive/linux-amd64/naive-upx.tar.gz) |
| `linux-arm64/naive.tar.gz` | `raw` | 4.95 MiB | 12.56 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-arm64/naive.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-arm64/naive.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-arm64/naive.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/naive/linux-arm64/naive.tar.gz) |
| `linux-arm64/naive-upx.tar.gz` | `upx` (upx -9) | 4.39 MiB | 4.50 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-arm64/naive-upx.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-arm64/naive-upx.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-arm64/naive-upx.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/naive/linux-arm64/naive-upx.tar.gz) |
| `linux-armv5/naive.tar.gz` | `raw` | 4.63 MiB | 10.10 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-armv5/naive.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-armv5/naive.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-armv5/naive.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/naive/linux-armv5/naive.tar.gz) |
| `linux-armv7/naive.tar.gz` | `raw` | 4.63 MiB | 10.10 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-armv7/naive.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-armv7/naive.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-armv7/naive.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/naive/linux-armv7/naive.tar.gz) |
| `linux-armv7/naive-upx.tar.gz` | `upx` (upx -9 --lzma) | 3.63 MiB | 3.63 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-armv7/naive-upx.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-armv7/naive-upx.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/naive/linux-armv7/naive-upx.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/naive/linux-armv7/naive-upx.tar.gz) |

### [`xray`](https://github.com/XTLS/Xray-core) ([v26.9.30](https://github.com/XTLS/Xray-core/releases/tag/v26.9.30))

更新于 `2026-12-04T01:58:01Z`

| 文件 | 变体 | 归档体积 | 解压后体积 | testingcf | fastly | jsDelivr | Raw |
| :--- | :--- | ---: | ---: | :---: | :---: | :---: | :---: |
| `linux-amd64/xray.tar.gz` | `raw` | 13.81 MiB | 36.32 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-amd64/xray.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-amd64/xray.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-amd64/xray.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/xray/linux-amd64/xray.tar.gz) |
| `linux-amd64/xray-upx.tar.gz` | `upx` (upx -9) | 13.37 MiB | 13.65 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-amd64/xray-upx.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-amd64/xray-upx.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-amd64/xray-upx.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/xray/linux-amd64/xray-upx.tar.gz) |
| `linux-arm64/xray.tar.gz` | `raw` | 12.33 MiB | 33.94 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-arm64/xray.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-arm64/xray.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-arm64/xray.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/xray/linux-arm64/xray.tar.gz) |
| `linux-arm64/xray-upx.tar.gz` | `upx` (upx -9) | 11.37 MiB | 11.70 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-arm64/xray-upx.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-arm64/xray-upx.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-arm64/xray-upx.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/xray/linux-arm64/xray-upx.tar.gz) |
| `linux-armv5/xray.tar.gz` | `raw` | 12.98 MiB | 35.19 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-armv5/xray.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-armv5/xray.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-armv5/xray.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/xray/linux-armv5/xray.tar.gz) |
| `linux-armv7/xray.tar.gz` | `raw` | 12.95 MiB | 35.13 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-armv7/xray.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-armv7/xray.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-armv7/xray.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/xray/linux-armv7/xray.tar.gz) |
| `linux-armv7/xray-upx.tar.gz` | `upx` (upx -9 --lzma) | 7.98 MiB | 7.98 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-armv7/xray-upx.tar.gz) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-armv7/xray-upx.tar.gz) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-armv7/xray-upx.tar.gz) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/bin/xray/linux-armv7/xray-upx.tar.gz) |
<!-- ASSETS_TABLE:END -->
