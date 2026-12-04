# bin/

存放常用命令行工具与网络组件的预编译二进制文件及更新脚本。每个架构目录同时提供**原版（非 UPX）**与 **`-upx` 压缩版**，按场景自由选用。

## 目录与命名规范

按 `<tool>/<os>-<arch>/` 组织，同目录内用文件名后缀区分原版与 UPX 版：

```text
bin/
├── xray/
│   ├── update.sh           # 从 XTLS/Xray-core 拉取并同时生成原版与 -upx 版
│   ├── latest.txt          # 当前版本 Tag
│   ├── manifest.json       # 结构化清单（版本、架构、原版/UPX 文件名、体积、SHA256/MD5、jsDelivr 可用性）
│   ├── sha256sum.txt       # SHA256 校验值（含原版与 -upx）
│   ├── md5sum.txt          # MD5 校验值（兼容路由器 BusyBox 环境）
│   ├── linux-amd64/
│   │   ├── xray            # 原版（非 UPX，>20MB 时请走 raw.githubusercontent.com）
│   │   └── xray-upx        # UPX 压缩版（<20MB，适合 jsDelivr CDN 与路由器）
│   ├── linux-arm64/
│   │   ├── xray
│   │   └── xray-upx
│   ├── linux-armv7/
│   │   ├── xray
│   │   └── xray-upx
│   └── linux-armv5/
│       ├── xray
│       └── xray-upx
└── naive/
    ├── update.sh
    ├── latest.txt
    ├── manifest.json
    ├── sha256sum.txt
    ├── md5sum.txt
    └── linux-{amd64,arm64,armv7,armv5}/
        ├── naive           # 原版（非 UPX）
        └── naive-upx       # UPX 压缩版
```

## 分架构 UPX 策略

| 架构 | UPX 策略 | 说明 |
| :--- | :--- | :--- |
| `linux-amd64` / `linux-arm64` | `upx-5.0.2`（或 `upx`）`--best` | 通用 x86_64 服务器、软路由与 ARM64 路由器 |
| `linux-armv7` | `upx-5.0.2`（或 `upx`）`--best --lzma` | 32 位 ARMv7 路由器，LZMA 压缩率更高 |
| `linux-armv5` | `upx-4.2.4` `--best --lzma` | 锁定 4.2.4 以保证老内核 ARMv5 的 LZMA 解压 stub 正常 |
| `darwin-*`（如后续扩展） | 仅产出原版，自动跳过 UPX | 避免破坏 macOS Mach-O 签名 |

## 更新方式

```bash
# 默认更新全部 4 个 Linux 架构（每个架构同时产出原版与 -upx 版）
./bin/naive/update.sh
./bin/xray/update.sh

# 追求极限压缩率可指定 --ultra-brute（耗时较长，适合 CI）
UPX_LEVEL=--ultra-brute ./bin/xray/update.sh

# 强制要求 UPX 存在（CI 或发布前推荐）
REQUIRE_UPX=1 ./bin/xray/update.sh

# 指定架构或固定版本
ARCHES="linux-arm64 linux-armv7 linux-armv5" ./bin/naive/update.sh v154.0.8037.49-5
USE_STABLE=1 ./bin/xray/update.sh
```
