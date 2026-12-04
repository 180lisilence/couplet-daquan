# 门联大全（Couplet）

黑底朱红春联随机展示应用（HarmonyOS HAP）。顶部标题 + 横批金字金边，上联居右、下联居左竖排；右下角红色胶囊按钮「换一副」随机切换，内置 16 副新春对联。

## 标识信息

| 项 | 值 |
| --- | --- |
| 市场编号 | 21 |
| 包名 | `com.yunke.couplet` |
| versionCode | 1000000 |
| versionName | 1.0.0 |
| 产物类型 | HarmonyOS HAP（unsigned） |
| GitHub 仓库（规划） | `180lisilence/couplet-daquan` |
| Gitee 镜像（规划） | `lcllllllliiiiiii/couplet-daquan` |
| Release Tag | `v1.0.0` |

## 目录结构

```
23-门联大全/
├── AppScope/                     # 应用级配置与应用名
│   ├── app.json5
│   └── resources/base/element/string.json
├── entry/
│   ├── build-profile.json5
│   ├── hvigorfile.ts
│   ├── oh-package.json5
│   └── src/main/
│       ├── module.json5
│       ├── ets/
│       │   ├── entryability/EntryAbility.ets
│       │   └── pages/Index.ets
│       └── resources/base/
│           ├── element/{string,color}.json
│           ├── profile/main_pages.json
│           └── media/           # 占位图标（待替换为春联主题）
├── hvigor/hvigor-config.json5
├── tools/
│   ├── build.ps1                # hvigor 构建脚本
│   └── publish_market.py        # 源1 市场投递（HAP 适配，幂等）
├── preview.html                  # 早期浏览器预览稿（留档）
└── dist/                        # 构建产物（不入库）
```

## 构建

> hvigor 要求工程根路径仅含英文/数字/连字符等合法字符，中文目录无法直接构建。
> 构建时把源码同步到英文临时目录（本机：`E:\new-address\couplet-build\Couplet`）后执行：

```powershell
.\tools\build.ps1 -Mode release
```

产物：`dist/Couplet-1.0.0-release-unsigned.hap`（未签名，沿用市场/HAP 运行器既有加载方式）。

## 待办 / 残留缺口

- 应用图标当前复用占位图，待替换为春联/福字主题图标。
- ArkTS 页面尚未在真机/模拟器运行验证；离线构建已通过，包内文案与编译产物校验通过。
- 市场截图（shots）尚未生成。
- 三源投递（源1 市场 inbox / 源3 GitHub / 源4 Gitee）待确认后执行。
