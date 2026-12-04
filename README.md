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
| GitHub 仓库 | `180lisilence/couplet-daquan` |
| Gitee 镜像 | `lcllllllliiiiiii/couplet-daquan` |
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
│           └── media/           # 春联/福字主题分层图标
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

## 本轮修复（大筛查后）

- 下载链接：21 号条目由 8443 旧机域切到本机 `59.110.105.227:8081` 直连，回读 200 且 sha256 匹配。
- 安全区避让：`EntryAbility` 读取系统/导航栏 AvoidArea 写入 AppStorage（topSafe/bottomSafe），页面顶部标题、底部计数与按钮叠加安全区高度。
- 字体：`fontFamily` 由逗号多值串改为单值 `KaiTi`，避免整串被当作单一字体名。
- 竖排自适应：联条字号随字数收缩（≥7 字 22、≥5 字 24、其余 26），内容超高可滚动，防止裁切。
- 横屏锁定：Ability 配置 `orientation: portrait`。
- 图标：补全 AppScope 与 entry 的分层图标（background/foreground/startIcon/layered_image.json），重绘为红底金字「福」主题；市场 `21_icon.png` 已投递。
- 归档：GitHub/Gitee 仓库已建，main 已推送，Release `v1.0.0` 已挂 HAP 资产；`latest.json` / `latest-gitee.json` 已回填下载地址。

## 残留 / 待真机验证

- HAP 仍为 unsigned：能否被 HAP 运行器正常安装加载，需真机/模拟器实测确认；正式上架需正式证书签名。
- ArkTS 页面尚未在真机/模拟器运行验证；离线双模式构建通过，包内文案、资源表、编译产物校验通过。
- 市场截图（shots）为空，需真机运行后截取 1–3 张上传 `shots/21_*.png`。
- 最低 API 26（minAPIVersion 260000026），低于该版本的鸿蒙设备无法安装，需对照目标设备系统版本。
- 已知链路限制：市场图标/截图的静态资源 URL 仍由扫描器拼到 8443 域（反代在旧机，本轮不可达）；包体直链已切 8081。Gitee Release 附件匿名直链返回 403（平台防盗链），源码镜像与附件上传均成功，兜底下载走源1 8081 或 GitHub Release。
