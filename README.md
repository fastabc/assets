# assets

公开的通用静态资源与 CDN 分发仓库，按**资源类型**统一组织（不按具体项目划分），用于托管常用的网络工具二进制包、代理分流规则、通用 Shell 脚本以及前端/面板压缩包，便于通过各类 CDN 稳定高速拉取。

## 目录架构

```text
.
├── bin/                   # 跨平台可执行二进制包（按工具名 / 平台架构组织）
│   ├── xray/              # Xray 二进制、版本清单与校验文件
│   └── naive/             # NaiveProxy 二进制、版本清单与校验文件
├── rules/                 # 代理分流规则与地理数据库
│   ├── clash/
│   │   ├── custom/        # 自定义维护的通用规则（.yaml / .list / .mrs）
│   │   └── vendor/        # 上游同步或镜像的规则集
│   └── geo/               # GeoIP / GeoSite 数据文件（.dat / .db / .mmdb）
├── scripts/               # 通用 Shell 运维与安装脚本
│   ├── install/           # 环境初始化与组件安装脚本
│   └── tools/             # 诊断、更新、维护辅助脚本
└── archives/              # 各类压缩包与静态资源包（.zip / .tar.gz）
    └── zashboard/         # Zashboard 面板静态包（如 dist-no-fonts.zip）
```

> 每个一级目录下均包含对应的 `README.md`，说明该分类的命名约定、校验方式与示例。

## CDN 访问方式

将 `<ref>`（分支名如 `main`、Tag 如 `v1.0.0` 或 Commit SHA）和 `<path>` 替换为实际值即可：

| 通道 | URL 模板 | 适用场景与特点 |
| :--- | :--- | :--- |
| jsDelivr (CF) | `https://testingcf.jsdelivr.net/gh/fastabc/assets@<ref>/<path>` | Cloudflare 节点，国内网络通常较稳定；单文件上限 20 MB |
| jsDelivr (Fastly) | `https://fastly.jsdelivr.net/gh/fastabc/assets@<ref>/<path>` | Fastly 节点，作为主备切换通道；单文件上限 20 MB |
| jsDelivr (默认) | `https://cdn.jsdelivr.net/gh/fastabc/assets@<ref>/<path>` | jsDelivr 自动调度节点；单文件上限 20 MB |
| GitHub Raw | `https://raw.githubusercontent.com/fastabc/assets/<ref>/<path>` | GitHub 源站直连，提交后立即生效，不受 20 MB 限制 |

### 常用示例

**1. 拉取二进制或压缩包**

```bash
# 下载 zashboard 压缩包
curl -fsSL "https://testingcf.jsdelivr.net/gh/fastabc/assets@main/archives/zashboard/dist-no-fonts.zip" \
  -o dist-no-fonts.zip

# 下载指定架构的二进制包并校验
curl -fsSL "https://testingcf.jsdelivr.net/gh/fastabc/assets@main/bin/xray/linux-arm64/xray" \
  -o xray && chmod +x xray
```

**2. 在 Clash / Mihomo 中引用规则集**

```yaml
rule-providers:
  custom-direct:
    type: http
    behavior: classical
    format: yaml
    url: "https://testingcf.jsdelivr.net/gh/fastabc/assets@main/rules/clash/custom/direct.yaml"
    path: ./ruleset/custom-direct.yaml
    interval: 86400
```

**3. 远程执行或下载 Shell 脚本**

```bash
curl -fsSL "https://fastly.jsdelivr.net/gh/fastabc/assets@main/scripts/tools/example.sh" -o example.sh
bash example.sh
```

## CDN 使用注意事项

1. **单文件大小限制**：jsDelivr 对单文件有 **20 MB** 限制。二进制文件如接近或超过 20 MB，建议压缩为 `.tar.gz`/`.zip` 存放，或改用 `raw.githubusercontent.com`（GitHub 单文件软限制 50 MB / 硬限制 100 MB）。
2. **缓存与版本锁定**：
   - 使用 `@main` 方便自动获取最新规则，但 jsDelivr 存在缓存延迟（最长可达 12–24 小时）。
   - 对稳定性敏感的二进制与脚本，建议使用 `@<tag>`（如 `@v1.0.0`）或 `@<commit-sha>` 锁定不可变版本。
   - 如需手动刷新 `@main` 缓存，可访问：
     `https://purge.jsdelivr.net/gh/<owner>/<repo>@main/<path>`
3. **文件命名规范**：全小写、使用 `-` 连接词、禁止空格与中文路径，确保在各类 URL 编码与 Shell 环境下零歧义。
4. **公开仓库安全原则**：本仓库为公开仓库，**严禁**提交任何密钥、Token、私网 IP、私有域名、账号凭证或项目内部敏感信息。
