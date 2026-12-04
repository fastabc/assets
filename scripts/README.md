# scripts/

存放可复用的通用 Shell 脚本，按功能职责分类。

## 目录规范

```text
scripts/
├── install/               # 环境初始化、组件安装与部署脚本
└── tools/                 # 通用工具库、诊断与维护脚本
    └── gh_release_lib.sh  # 公用 GitHub Release / CDN 资源下载与校验函数库
```

## `gh_release_lib.sh` 核心能力

供 `bin/*/update.sh`、`rules/geo/update.sh` 等更新脚本通过 `source` 复用：

- **版本解析**：`resolve_release_version`、`resolve_prerelease_version`（支持 `VERSION` 固定版本与 `GITHUB_TOKEN` 防限流）。
- **二进制拉取**：`download_release_bin <file_arch> <out_dir> [upx_flags...]`，自动下载、解压（`.zip` / `.tar.xz` / `.tar.gz`）、可选 UPX 压缩并原子落盘。
- **多镜源回退**：`download_url <dest> <verify_fn> <url1> [url2 ...]`，支持 CDN 优先、GitHub 源站兜底与大小/完整性校验。
- **清单与告警**：自动生成 `sha256sum.txt`、`md5sum.txt`、`latest.txt`、`updated.txt`，并对超过 jsDelivr 20 MB 限制的文件输出提醒。
