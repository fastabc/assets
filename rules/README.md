# rules/

存放代理分流规则集与地理数据库，按**规则格式与来源**分类，不按具体项目命名。

## 目录规范

```text
rules/
├── clash/
│   ├── custom/        # 自定义维护规则（按用途命名，如 direct.yaml、proxy.yaml、ai.yaml、apple.list）
│   └── vendor/        # 上游同步或镜像的规则集（可按上游名建子目录）
└── geo/               # GeoIP / GeoSite / MMDB 数据库与 CIDR/域名列表
    ├── update.sh      # 按分组拉取并更新 manifest.json 与根索引
    ├── manifest.json  # 唯一清单（更新时间、分组、上游来源、SHA256/MD5）
    ├── meta/          # MetaCubeX/meta-rules-dat（lite 与完整版 .dat）
    ├── loyalsoldier/  # Loyalsoldier/v2ray-rules-dat（.dat）
    ├── mmdb/          # P3TERX/GeoLite.mmdb（Country / ASN）
    └── lists/         # chnroutes2、chn-cidr-list、china_ip_list、dnsmasq-china-list
```

## 更新 Geo 资源

```bash
# 默认仅更新精简版（MetaCubeX geoip-lite.dat / geosite-lite.dat）
./rules/geo/update.sh

# 按需组合更新（支持：lite / meta / loyalsoldier / mmdb / lists / all）
./rules/geo/update.sh lite mmdb lists
./rules/geo/update.sh all
```

## 命名与安全建议

- 文件名使用小写字母与短横线（如 `custom-direct.yaml`、`cn-media.mrs`、`ai-services.list`）。
- Clash / Mihomo 规则建议在文件头部注释说明用途、规则类型（`domain` / `ipcidr` / `classical`）与更新时间。
- 避免在规则文件中写入私有内网域名、敏感业务域名或特定项目标识。

## 当前 Geo 资源与体积

<!-- ASSETS_TABLE:START -->
### `geo`

更新于 `2026-12-04T01:58:02Z`

| 文件 | 分组 | 上游来源 | 体积 | testingcf | fastly | jsDelivr | Raw |
| :--- | :--- | :--- | ---: | :---: | :---: | :---: | :---: |
| `meta/geoip-lite.dat` | `lite` | [`MetaCubeX/meta-rules-dat`](https://github.com/MetaCubeX/meta-rules-dat) | 207.3 KiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/rules/geo/meta/geoip-lite.dat) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/rules/geo/meta/geoip-lite.dat) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/rules/geo/meta/geoip-lite.dat) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/rules/geo/meta/geoip-lite.dat) |
| `meta/geosite-lite.dat` | `lite` | [`MetaCubeX/meta-rules-dat`](https://github.com/MetaCubeX/meta-rules-dat) | 172.5 KiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/rules/geo/meta/geosite-lite.dat) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/rules/geo/meta/geosite-lite.dat) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/rules/geo/meta/geosite-lite.dat) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/rules/geo/meta/geosite-lite.dat) |
<!-- ASSETS_TABLE:END -->
