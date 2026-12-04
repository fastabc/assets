# bin/

存放常用命令行工具与网络组件的预编译二进制文件及更新脚本。采用**方案 A（按架构直出 UPX 压缩成品）**，确保文件体积控制在 jsDelivr 20 MB 单文件限制内并适配路由器有限 Flash 空间。

## 目录规范

按 `<tool>/<os>-<arch>/<tool>` 组织，并在 `<tool>/` 根目录维护更新脚本、版本清单、构建记录与校验文件：

```text
bin/
├── xray/
│   ├── update.sh           # 从 XTLS/Xray-core 拉取最新预发布/正式版并按架构 UPX 压缩
│   ├── latest.txt          # 当前版本 Tag
│   ├── manifest.txt        # 各架构压缩前后体积与 UPX 参数记录
│   ├── sha256sum.txt       # SHA256 校验值
│   ├── md5sum.txt          # MD5 校验值（兼容路由器 BusyBox 环境）
│   ├── linux-amd64/xray
│   ├── linux-arm64/xray
│   ├── linux-armv7/xray
│   └── linux-armv5/xray
└── naive/
    ├── update.sh           # 从 klzgrad/naiveproxy 拉取最新正式版并按架构 UPX 压缩
    ├── latest.txt
    ├── manifest.txt
    ├── sha256sum.txt
    ├── md5sum.txt
    ├── linux-amd64/naive
    ├── linux-arm64/naive
    ├── linux-armv7/naive
    └── linux-armv5/naive
```

## 分架构 UPX 策略

| 架构 | UPX 策略 | 说明 |
| :--- | :--- | :--- |
| `linux-amd64` / `linux-arm64` | `upx-5.0.2`（或 `upx`）`--ultra-brute` | 通用 x86_64 服务器、软路由与 ARM64 路由器 |
| `linux-armv7` | `upx-5.0.2`（或 `upx`）`--ultra-brute --lzma` | 32 位 ARMv7 路由器，LZMA 压缩率更高 |
| `linux-armv5` | `upx-4.2.4` `--ultra-brute --lzma` | 锁定 4.2.4 以保证老内核 ARMv5 的 LZMA 解压 stub 正常 |
| `darwin-*`（如后续扩展） | 自动跳过 UPX | 避免破坏 macOS Mach-O 签名 |

## 更新方式

```bash
# 默认更新全部 4 个 Linux 架构（linux-amd64 linux-arm64 linux-armv7 linux-armv5）
./bin/naive/update.sh
./bin/xray/update.sh

# 强制要求 UPX 存在（CI 或发布前推荐，避免静默落盘未压缩大文件）
REQUIRE_UPX=1 ./bin/xray/update.sh

# 指定架构或固定版本
ARCHES="linux-arm64 linux-armv7 linux-armv5" ./bin/naive/update.sh v134.0.6998.165-1
USE_STABLE=1 ./bin/xray/update.sh
```
