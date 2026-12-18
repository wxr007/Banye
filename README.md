<div align=center>

<h1>Banye</h1>

<img src="assets/images/logo/logo_rounded.png" width=200></img>

<img src="https://img.shields.io/badge/Android%20TV-3DDC84?style=for-the-badge&logo=androidtv&logoColor=white"></img>
<img src="https://img.shields.io/badge/Android-3DDC84?style=for-the-badge&logo=android&logoColor=white"></img>
<img src="https://img.shields.io/badge/Flutter-03A9F4?style=for-the-badge&logo=flutter&logoColor=white"></img>
<img src="https://img.shields.io/badge/License-GPL--3.0-blue?style=for-the-badge"></img>

<p><b>专注 Android TV 的番剧采集与在线观看客户端</b><br>基于 <a href="https://github.com/Predidit/Kazumi">Predidit/Kazumi</a> 的个人魔改版，全程用遥控器从找番看到大结局。</p>
</div>

> **这不是官方项目。** 与上游作者、官方仓库无关，也**没有向上游提 PR 的打算**。
> 改动全部由个人需求驱动，按自己手头的源和用法维护，不承诺功能通用性。

## 项目定位

上游 [Kazumi](https://github.com/Predidit/Kazumi) 是面向手机和桌面的 Flutter 番剧客户端。
本仓库把 **Android TV / 电视盒子** 当作首要目标平台：不是把手机界面压到大屏上凑合，而是一套独立的电视界面，
从首页浏览、搜索、追番、时间表到选集播放，每个页面都按「方向键移动焦点、确定键激活、返回键回退」的遥控器逻辑重新实现。

- **同一份 APK，自动识别电视**：启动时检测到电视设备（`android.software.leanback` 特性或电视 UI 模式）即进入电视界面；手机 / 平板仍走官方原版界面。
- **遥控器优先**：不依赖触摸和鼠标，所有页面、弹窗、引导流程都有清晰的焦点态（放大、描边、光晕）与合理的默认焦点。
- **大屏适配**：深色主题，按 720 逻辑高度整体缩放，兼容 720p / 1080p / 4K 电视与不同屏幕密度。
- **界面参考 [KazumiTV](https://github.com/Azor287/KazumiTV)**：布局与遥控器操作逻辑对齐 KazumiTV 的电视端实现。

应用显示名是 **Banye**，Android 的 `applicationId` 为 `com.patch.banye`，与官方版 `com.predidit.kazumi` 不冲突，
**Android / Android TV 上都可以与官方版同时安装**。

配套的规则仓库在 [**AzlmZ-del/Kazumi-Plus-Rules**](https://github.com/AzlmZ-del/Kazumi-Plus-Rules)。

## 电视端界面与功能

| 页面 | 说明 |
|---|---|
| **顶部导航** | 搜索按钮 + 推荐 / 时间表 / 追番 / 历史四个页签 + 设置入口；各页签独立保持状态 |
| **推荐** | 热门番组与番组标签筛选，竖版海报网格，焦点卡片放大描边，选定进入番剧详情 |
| **搜索** | 确定键呼出系统输入法输入关键词，展示最近搜索与结果网格，单条规则搜索受限时可换词重试 |
| **时间表** | 周一至周日切换，支持按热度 / 评分 / 默认排序，当天无番组时给出提示 |
| **追番** | 全部及各收藏状态筛选，显示番组总数，空状态带引导文案 |
| **历史** | 横版海报卡片，显示看到第几话与观看进度，确定键直接续播，支持确认后清空 |
| **番剧详情** | 海报、评分、排名、首播日期、简介、追番状态（可修改）；「开始观看」会搜索全部已装规则并列出播放源，确认后进入播放 |
| **播放器** | 进度条与底部按钮（快退、播放/暂停、快进、上一集、下一集、选集、弹幕开关）；选集面板按线路 / 剧集分组，支持切换线路与剧集；快进快退步长跟随设置（默认 10 秒）；解析失败、需要验证等情况有明确提示 |
| **设置** | 自动连播下一集、续播上次进度、默认开启弹幕三个播放开关；规则管理入口；关于（版本信息） |
| **规则管理** | 「已安装规则」与「规则仓库」两个独立滚动页签，可安装、更新、删除（带确认弹窗）规则，支持刷新仓库与失败重试 |
| **首次引导** | 引导步骤、更新源选择等对电视端做了焦点适配，设置完成后直接进入电视主界面 |

电视端的系统声明也一并补齐：Manifest 注册了 `LEANBACK_LAUNCHER` 桌面入口与电视 Banner（`tv_banner`），
并声明 `android.software.leanback` 与 `android.hardware.touchscreen` 均非必需，所以手机也能正常安装同一份 APK。

### 遥控器按键

| 场景 | 按键 |
|---|---|
| 界面浏览 | 方向键移动焦点，确定键激活；返回键回上一级 / 回到推荐页，推荐页 2 秒内再按一次返回退出应用 |
| 播放中（控件隐藏） | 左 / 右快退、快进；上 / 下或确定键呼出控件；播放/暂停键切换播放 |
| 播放中（控件显示） | 方向键在进度条与底部按钮间移动，进度条上左 / 右快进快退；确定键激活；返回键收起控件 |
| 选集面板 | 方向键移动，确定键切换线路 / 剧集，返回键关闭 |
| 弹窗 / 设置项 | 确定键切换开关或确认，返回键取消 |

### 在非电视设备上调试电视界面

模拟器（Android TV 镜像）通常能被自动识别；也可以强制进入电视界面：

- 构建或运行时传 `--dart-define=BANYE_TV=true`；
- 或把存储里的设置项 `tvMode` 置为 `true`，下次启动即按电视模式运行。

## 相对上游的主要改动

以下按当前源码说明，部分改动可能尚未包含在最新安装包中，已发布内容请以对应 Release 的说明为准。

| 功能 | 说明 |
|---|---|
| **独立电视界面** | 整套 Android TV 专用页面（推荐 / 搜索 / 时间表 / 追番 / 历史 / 详情 / 播放器 / 设置 / 规则管理），遥控器焦点体系与电视 Banner、桌面入口 |
| **多规则仓库** | 可同时挂多个第三方仓库，规则条目记录来源；目录聚合、同名去重、按仓库地址路由下载，另有独立管理页 |
| **内置个人仓库** | 官方仓库与 `AzlmZ-del/Kazumi-Plus-Rules` 均内置，可关闭、不可删除；首次使用默认只启用个人仓库，官方仓库可手动开启 |
| **网络加速** | Bangumi 接口与图片各自选择直连 / ECH / 镜像；规则仓库选择 GitHub 直连或镜像，提供 gh-proxy、ghfast、jsDelivr、GitCode 等选项和延迟检测 |
| **规则登录与播放接口** | 规则可声明登录流程，本地保存凭据并缓存、复用登录令牌；可通过播放接口解析视频直链 |
| **详情页增强** | 剧集页签、已播出/未播出区分、剧集简介内联展开、独立剧集讨论页和内部浏览器 |
| **Bangumi** | R18 条目搜索、无中文名条目可选保留；部分评论请求在镜像失败时回退官方 ECH 通道，有权限要求的内容仍需有效账号授权 |
| **时间表增强** | 按放送时刻分组，显示平台档期与剧集标签；平台链接可在内部浏览器或系统浏览器中打开 |
| **下载增强** | 下载线路选择、从已有记录继续添加剧集；Android 可将已下载的本地 HLS 重封装为 MP4，并保留独立的弹幕缓存文件 |
| **同步与备份** | 扩展 Bangumi Token / 网页会话登录与追番冲突处理；WebDAV 可选同步历史、收藏、弹幕屏蔽词及备份账号信息，另有本地备份与恢复 |
| **arm64 与 32 位包** | 同时提供 arm64-v8a 与 armeabi-v7a APK，兼顾新电视 / 盒子与 32 位老设备 |

规则仓库的镜像改写只作用于两个内置仓库，第三方仓库按其配置地址访问。
GitCode 只镜像官方仓库，个人仓库在该选项下回退到 gh-proxy。

## 安装（Android TV）

从本仓库的 [Releases](https://github.com/wxr007/Banye/releases) 下载 APK，按设备选择架构：

| 安装包 | 适用设备 |
|---|---|
| **arm64-v8a APK** | 绝大多数现代智能电视、Android TV 盒子、投影仪 |
| **armeabi-v7a APK** | 32 位老电视 / 老盒子，或不确定架构时先试这个 |

不提供其他 Android 架构的发布包。安装方式任选其一：

- **U 盘安装**：拷到 U 盘插到电视上，用电视自带的文件管理器或 TV 版文件管理应用打开安装；
- **adb 安装**：在电脑上执行 `adb install -r Banye-xxx.apk`（电视需先打开开发者选项与 USB / 网络调试）。

装好后应用会出现在电视桌面的应用列表中（带专用 Banner 图标），点开即进入电视界面。
同一份 APK 装到手机上仍使用官方原版界面。

**设置 → 关于 → 检查更新** 读取本仓库的最新 Release，可直接下载对应架构的安装包并调用系统安装器。

> Android 覆盖升级需要包名、签名一致，且版本码不低于已安装版本。
> 早期 debug 签名或使用不同密钥的自编译包，无法直接覆盖发布包，可能出现
> `INSTALL_FAILED_UPDATE_INCOMPATIBLE`。需要卸载时，请先备份数据。

### 其他平台

同一份 APK 在手机 / 平板上使用上游原版手机界面；Windows 等桌面平台的构建配置和 Release 仍保留上游支持，
但**不是本仓库的维护重点**，按自己的设备和源选用，兼容性以实际运行结果为准。

## 规则与兼容性

当前上游也支持 JSON API 规则与验证码配置。搜索和章节可分别选择 XPath / API，
也可混合使用；API 模式本身不要求使用本版。以下区分上游共有字段与本版扩展：

| 字段 | 用途 | 兼容性 |
|---|---|---|
| `searchMode` / `chapterMode` | 分别选择 `xpath` 或 `api` | 当前上游已支持 |
| `searchApiConfig` / `chapterApiConfig` | API 请求与响应字段映射 | 当前上游已支持 |
| `chapterApiConfig.episodePage` | 生成剧集播放页 URL 的模板 | 当前上游已支持 |
| `antiCrawlerConfig` | XPath 搜索的验证码配置 | 当前上游已支持 |
| `auth` | 登录请求、`tokenPath` 与令牌请求头 | 本版扩展 |
| `chapterApiConfig.play` | 将剧集入口解析为媒体直链的 API 配置 | 本版扩展 |

依赖 `auth` 或 `chapterApiConfig.play` 的规则需要本版；当前上游会忽略这些扩展，
重新保存或导出时也不会保留。配置 `play` 后会跳过 WebView，接口解析失败时不会自动回退到 WebView。
规则文件只描述登录流程，账号密码由用户在客户端填写。

## 构建

当前配置要求 **Flutter `>=3.50.3`**、Dart `>=3.10.0 <4.0.0`；可使用 Flutter 3.50.3
及其自带的 Dart。工具链准备见 [Flutter 官方文档](https://docs.flutter.dev/get-started/install)。
依赖还包含 GitHub 与原生构建资源，构建时需要相应的网络访问能力。

Android 还需准备 Android SDK、JDK（Android 发布工作流使用 JDK 21），当前固定 NDK 为 `28.2.13676358`。

弹弹play 与 Bangumi 镜像接口的签名凭据通过以下四个 `--dart-define` 注入；
凭据读取代码使用 `String.fromEnvironment`，默认值为空。未提供凭据时，相关接口可能不可用。
Flutter 不会自动加载 `.env`；本机私有构建脚本未纳入版本库，公开构建请使用 Flutter 命令。

先在仓库根目录获取依赖：

```bash
flutter pub get
```

Android arm64 示例（以下为 Bash 的续行语法，将占位值换成自己的凭据）：

```bash
flutter build apk --release --split-per-abi --target-platform android-arm64 \
  --dart-define=DANDANAPI_APPID=YOUR_DANDAN_APPID \
  --dart-define=DANDANAPI_KEY=YOUR_DANDAN_KEY \
  --dart-define=BANYE_APPID=YOUR_MIRROR_APPID \
  --dart-define=BANYE_KEY=YOUR_MIRROR_KEY
```

产物为 `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`；32 位包将 `android-arm64` 换成 `android-arm`。
调试电视界面可在命令末尾追加 `--dart-define=BANYE_TV=true` 强制进入电视模式。

Android 签名从本地 `android/key.properties` 读取，文件中的 `storeFile` 相对 `android/` 目录解析。
未配置时会使用 debug 密钥，即使指定 `--release` 也无法覆盖使用发布密钥签名的版本。

Windows 等桌面平台如需自行构建，沿用上游的 Flutter 构建方式（`flutter build windows --release`，同样注入上面四个 `--dart-define`），
本仓库不保证其与电视端的同步程度。

## 免责声明

本项目基于 GNU 通用许可证第 3 版（GPL-3.0）授权。**不提供任何视频内容**，
不内嵌视频文件、字幕或账号，规则只描述公开站点的搜索、章节与播放接口。

不保证适用性、可靠性或准确性。在法律允许的最大范围内，作者与贡献者不承担任何因使用
本软件而产生的直接、间接、偶然、特殊或后果性损害赔偿责任。

使用本项目需遵守所在地法律法规，不得进行任何侵犯第三方知识产权的行为。

## 致谢

电视端的界面布局与遥控器操作逻辑参考 [KazumiTV](https://github.com/Azor287/KazumiTV)。

图标来自 [Yuquanaaa](https://www.pixiv.net/users/66219277) 发表在
[Pixiv](https://www.pixiv.net/artworks/116666979) 上的作品，版权归原作者所有，
本项目已获授权使用。**该图标不是自由使用的**，未经原作者明确授权，任何人不得擅自使用、
复制、修改或分发。内嵌字体为 [Mi Sans](https://hyperos.mi.com/font/zh/details/sc/)，
由 [Xiaomi](https://www.mi.com/index.html) 开发并拥有版权。

上游生态里的这些项目撑起了本版绝大部分能力：[XpathSelector](https://github.com/simonkimi/xpath_selector)、
[弹弹play](https://www.dandanplay.com/)、[Bangumi](https://bangumi.tv/)、
[Anime4K](https://github.com/bloc97/Anime4K)、[SyncPlay](https://github.com/Syncplay/syncplay)、
[trace.moe](https://trace.moe)、[media-kit](https://github.com/media-kit/media-kit)、
[avbuild](https://github.com/wang-bin/avbuild)、[hive](https://github.com/isar/hive)，
以及 [上游所有贡献者](https://github.com/Predidit/Kazumi/graphs/contributors)。