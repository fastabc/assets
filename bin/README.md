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
