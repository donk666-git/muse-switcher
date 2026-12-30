# Muse 切换栏 · Muse Switcher

用一条悬浮在桌面上的小工具栏，在 Muse 原生应用和多个独立的 Chrome 账号窗口间切换。四账号头像模式横排 **168 × 38 点**，竖排 **38 × 168 点**。

A compact macOS switcher for the native Muse app and separate Chrome profiles. Built with Swift and AppKit, without third-party dependencies.

<p align="center"><img src="docs/preview.png" width="578" alt="两侧竖排、中间横排，可选头像或名称模式，彩色外圈表示前台账号"></p>

## 快速开始

需要 macOS 12 或更新版本、Xcode 命令行工具（Swift 5.7+）和 Muse 桌面应用（`com.meta.endo`）。使用副账号时还需要 Google Chrome 稳定版。

如果没有 Swift，先在终端运行 `xcode-select --install`。安装完成后执行以下命令。

```sh
git clone https://github.com/donk666-git/muse-switcher.git
cd muse-switcher
./install.sh
```

脚本在项目目录生成并打开 `Muse切换栏.app`。只编译时使用 `./install.sh --build-only`。如需长期使用，可退出切换栏，将生成的 App 拖到“应用程序”后再打开。更新前请先退出旧版。应用使用本地临时签名，不含开发者公证的预编译包。

1. **点第一个头像**打开主账号。切换栏通过系统重新打开 Muse，即使应用仍在运行、主窗口已关闭，也能请求恢复窗口。
2. **点其他头像**打开对应的 Chrome 独立资料目录，首次使用请分别登录。再次点击会优先激活已有进程。默认打开 `https://muse.ai/`。
3. **单击六点把手**或右键点切换栏，选择「顶部横排」「底部横排」「左侧竖排」或「右侧竖排」。再选同一项可以沿该边重新居中。

## 桌面布局

- **拖动吸附**　把手在横排左端、竖排上端。拖到可用区域的任一边缘松开，切换栏会自动调整方向，并在菜单栏、Dock 或屏幕边缘内侧留出 8 点空隙。
- **自由摆放**　拖离边缘松手会保留当前方向。重启后会恢复上次的布局和相对位置。
- **显示名称**　横排和竖排分别记忆「显示账号名称」开关。竖排默认只显示头像，开启名称后向屏幕内侧展开。悬停可查看名称，彩色外圈跟随前台账号。

## 个性化

首次启动会把 [示例配置](accounts.example.json) 复制到 `~/Library/Application Support/MuseSwitcher/accounts.json`。通过菜单“打开配置文件夹…”修改它，然后选择“重新载入配置”。本地修改会保留到下次更新。

```json
[
  { "id": 1, "name": "个人" },
  { "id": 2, "name": "工作" },
  { "id": 3, "name": "演示", "launcher": "Muse 账号3.app" }
]
```

| 配置 | 作用 |
| --- | --- |
| `id` | 1 至 9 的唯一整数，第一项必须为 1。副账号的编号决定 Chrome 资料目录，改名时保留编号即可。 |
| `name` | 单行显示名称。 |
| `launcher` | 副账号可选。填写你信任的、位于 `~/Desktop/Muse 多账号/` 下的启动器文件名。留空请删除整个字段。 |
| `1.png`、`2.png` 等 | 在配置文件夹放入同编号的 PNG 头像。缺少头像时显示默认编号或“主”字。 |

**已经有自己的启动器？** 只有在没有找到对应进程时才会运行指定的启动器。它应以 `--user-data-dir="$HOME/Library/Application Support/MuseMultiAccount/account-N"` 启动 Chrome，其中 N 为账号编号。切换栏按完整目录匹配进程，同一目录下的多个窗口由 Chrome 决定前后顺序。

## 隐私与故障排查

- 切换栏在本机读取候选 Chrome 进程的启动参数，匹配资料目录。它不保存命令行，不读取 Cookie、密码或页面内容，也没有遥测。Muse、Chrome 和自定义启动器各自的网络行为由其自身决定。
- 默认模式无需辅助功能或屏幕录制权限。选择桌面启动器时，macOS 可能会请求桌面文件夹访问权限。只使用自己确认过的启动器。
- 副账号的登录状态由 Chrome 保存在 `~/Library/Application Support/MuseMultiAccount/account-N`。请勿上传这些目录、个人配置或头像。移除切换栏不会删除 Chrome 资料。
- 主账号打不开时，确认已安装匹配的原生应用。副账号找不到窗口时，核对资料目录、编号与启动器名称。只剩后台 Chrome 进程时，可以退出该独立实例后再点击。
- 配置格式错误时会提示并保留已加载的列表。首次启动读取失败时，只显示主账号，修复配置后重新载入即可。

## 开发与测试

```sh
./Tests/run.sh
./install.sh --build-only
```

测试覆盖配置校验、启动参数、目录精确匹配、四边定位、布局恢复和跨屏坐标。手动验收时可关闭 Muse 主窗口后点击第一个头像，再在多个 Chrome 账号间切换，确认没有额外窗口，最后检查拖动、名称显示和重启后的位置。

此项目为非官方工具，与 Muse 及 Google 无隶属关系。代码按 [MIT 许可证](LICENSE) 发布，第三方名称及商标归各自所有者。
