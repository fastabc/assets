# archives/

存放各类静态资源压缩包（`.zip`、`.tar.gz` 等），例如 Web 管理面板、前端静态构建产物或其他通用归档包。

## 目录规范

按资源/组件名称建目录，以 `manifest.json` 作为唯一版本与校验清单：

```text
archives/
└── zashboard/
    ├── get_latest.sh       # 从 Zephyruso/zashboard 拉取指定变体，默认 dist-no-fonts.zip
    ├── manifest.json       # 唯一清单（版本、变体、体积、SHA256/MD5、jsDelivr 可用性）
    └── dist-no-fonts.zip
```

## Zashboard 更新方式

```bash
# 默认拉取 dist-no-fonts.zip（无字体、体积最小）
./archives/zashboard/get_latest.sh

# 指定多个变体（支持简写：no-fonts / full / cdn-fonts / firasans / misans / pingfang / sarasa / all）
./archives/zashboard/get_latest.sh no-fonts full
./archives/zashboard/get_latest.sh pingfang

# 固定版本或通过环境变量传入列表
VERSION=v3.30.0 ./archives/zashboard/get_latest.sh no-fonts
ASSETS="no-fonts cdn-fonts" ./archives/zashboard/get_latest.sh
```

## 注意事项

- 如需通过 jsDelivr 分发，请确保单个归档文件不超过 **20 MB**。
- 更新归档包时脚本会自动校验 ZIP 完整性并同步更新 `manifest.json` 与仓库根索引。

## 当前归档包与体积

<!-- ASSETS_TABLE:START -->
### [`zashboard`](https://github.com/Zephyruso/zashboard) ([v3.30.0](https://github.com/Zephyruso/zashboard/releases/tag/v3.30.0))

更新于 `2026-12-04T01:58:02Z`

| 文件 | 变体 | 体积 | testingcf | fastly | jsDelivr | Raw |
| :--- | :--- | ---: | :---: | :---: | :---: | :---: |
| `dist-no-fonts.zip` | `no-fonts` | 2.76 MiB | [CF](https://testingcf.jsdelivr.net/gh/fastabc/assets@main/archives/zashboard/dist-no-fonts.zip) | [Fastly](https://fastly.jsdelivr.net/gh/fastabc/assets@main/archives/zashboard/dist-no-fonts.zip) | [CDN](https://cdn.jsdelivr.net/gh/fastabc/assets@main/archives/zashboard/dist-no-fonts.zip) | [Raw](https://raw.githubusercontent.com/fastabc/assets/main/archives/zashboard/dist-no-fonts.zip) |
<!-- ASSETS_TABLE:END -->
