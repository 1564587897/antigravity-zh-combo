# antigravity-zh-combo

给 **Google Antigravity 桌面版** 一键上中文界面，顺带把宠物和配额显示装上。

> 本仓库只有脚本，没有二进制。所有应用包都在运行时从上游官方 Release 下载，并按发布方提供的 SHA-256 校验后再替换。

---

## 它能做什么

装完之后你会得到：

- 完整中文界面：侧边栏、设置、原生菜单、系统托盘、权限确认弹窗
- 桌面宠物、5 小时 / 每周双配额环、上下文占用百分比、token 速度、26 周用量统计
- 一条命令随时还原到安装前的状态

## 它不做什么

- **不含任何 Google 文件**，也不打包中文包本体
- 不改动 Google 账号、不读取对话内容、不联网上报
- 不处理 Antigravity IDE、`agy` CLI、VS Code / JetBrains 插件

## 环境要求

| 项目 | 要求 |
|---|---|
| 系统 | Windows 10 / 11 |
| 客户端 | 已安装 Google Antigravity 桌面版 |
| 可选 | Node.js 18+（想要宠物与配额显示才需要，界面汉化不需要） |

版本必须严格匹配：脚本会读取本机客户端版本，只下载与它一一对应的汉化包；上游没发布对应版本时会直接中止，不会覆盖文件。

## 快速开始

**方式一：双击**

1. 下载本仓库（`Code → Download ZIP`，解压）
2. 完全退出 Antigravity
3. 双击 `一键汉化.bat`
4. 按提示等待完成，脚本会自动重新打开客户端

**方式二：命令行**

```powershell
# 只看看当前状态
powershell -ExecutionPolicy Bypass -File .\antigravity-zh.ps1 status

# 只检查上游有没有适配当前版本的包，不改任何文件
powershell -ExecutionPolicy Bypass -File .\antigravity-zh.ps1 check

# 先演练一遍，看看会做什么
powershell -ExecutionPolicy Bypass -File .\antigravity-zh.ps1 install -DryRun

# 正式安装（不带 GravMate）
powershell -ExecutionPolicy Bypass -File .\antigravity-zh.ps1 install

# 正式安装 + 宠物与配额
powershell -ExecutionPolicy Bypass -File .\antigravity-zh.ps1 install -WithGravMate
```

### 参数

| 参数 | 说明 |
|---|---|
| `-Mode` | `install`（默认）/ `restore` / `status` / `check` |
| `-WithGravMate` | 安装汉化后安装并应用 GravMate |
| `-DryRun` | 只打印动作，不写盘、不结束进程 |
| `-AppPath` | 客户端装在非默认目录时指定，例如 `-AppPath "D:\Apps\antigravity"` |
| `-BackupPath` | 还原时指定某个备份文件，默认用最新一份 |
| `-UpstreamRepo` | 更换上游汉化包来源，默认 `antigravity-cn-community/Antigravity-Chinese-Localization` |

## Antigravity 更新之后

官方更新会覆盖 `app.asar`，汉化和增强都会失效，重跑一次即可：

```powershell
.\antigravity-zh.ps1 install -WithGravMate
```

如果上游还没来得及适配新版本，脚本会在下载前就停下并提示你，**不会**把不匹配的包覆盖进去（这是白屏的常见原因）。

## 还原

```powershell
.\antigravity-zh.ps1 restore
```

或双击 `一键还原.bat`。备份放在 `%USERPROFILE%\.antigravity-zh\backups\`，按时间戳和原文件哈希命名，每次安装前都会自动备份一份，不会互相覆盖。

彻底清理：

```powershell
Remove-Item -Recurse -Force "$env:USERPROFILE\.antigravity-zh"
npm uninstall -g gravmate
Remove-Item -Recurse -Force "$env:USERPROFILE\.gravmate"
```

## 工作方式

```text
读取 %LOCALAPPDATA%\Programs\antigravity\Antigravity.exe 的版本号
        │
        ├─ 查询上游 Release：v<版本> 是否存在
        │        └─ 不存在 → 中止，不动任何文件
        │
        ├─ 下载 app.asar + SHA256SUMS.txt
        ├─ 本地比对 SHA-256 → 不匹配则中止
        ├─ 备份当前 app.asar 到 ~/.antigravity-zh/backups/
        ├─ 关闭客户端 → 替换 → 重启
        └─ 可选：npm i -g gravmate && gravmate apply
```

上图中每个环节的内容都由上游项目提供，本仓库只负责调用、校验与回滚：

| 环节 | 内容来源 | 许可 |
|---|---|---|
| 第 2–3 行：按版本查询并下载应用包 | [antigravity-cn-community/Antigravity-Chinese-Localization](https://github.com/antigravity-cn-community/Antigravity-Chinese-Localization) | MIT |
| 第 7 行：宠物、配额环、用量统计 | [DDiabolous/gravmate](https://github.com/DDiabolous/gravmate) | Apache-2.0 |

本仓库**不含任何 Google 文件**，也不复制上述两个项目的代码：应用包在运行时从上游 Release 下载，GravMate 通过 npm 安装，两者的许可与版权归属见 [ATTRIBUTION.md](ATTRIBUTION.md)。

日志写在 `%USERPROFILE%\.antigravity-zh\install.log`。

## 常见问题

**Q：会不会把我电脑搞白屏？**
A：有两个闸门：上游没有对应版本就中止；哈希对不上就中止。另有一次安装前备份，可用 `restore` 退回。风险不为零——它确实会替换客户端文件，但每一步都可回退。

**Q：为什么不用官方的语言设置？**
A：Antigravity 桌面版目前没有中文界面，也没有语言切换开关；界面文字硬编码在 `app.asar` 里，只能靠替换或注入。

**Q：装了之后账号安全吗？**
A：脚本不碰账号和登录态，也不读取对话内容。它替换的是界面资源文件。

**Q：为什么宠物和配额要单独装 GravMate？**
A：这两块能力来自 GravMate（Apache-2.0），不是汉化包的一部分。加上 `-WithGravMate` 就会一并装好，顺序由脚本保证。

## 反馈渠道（先看这里再提 issue）

本仓库只做编排：下载哪个包、校验、备份、替换、回滚。**词典内容和客户端增强不是本仓库维护的**，按问题类型分流：

| 你遇到的问题 | 去哪里反馈 |
|---|---|
| 译文缺失、译错、中英混排，新版界面没汉化 | [antigravity-cn-community/Antigravity-Chinese-Localization/issues](https://github.com/antigravity-cn-community/Antigravity-Chinese-Localization/issues) |
| 宠物不显示、配额环数字不对、用量统计异常 | [DDiabolous/gravmate/issues](https://github.com/DDiabolous/gravmate/issues) |
| 脚本本身：下载失败、哈希校验不通过、备份/还原有问题、版本识别错误 | 本仓库的 Issues |

分流的原因很简单：词条由上游社区维护，我要改也只能改他们的包，直接提到上游才能被真正修掉；反过来，脚本的问题提到上游同样没人接。

## 免责声明

- 本项目与 Google LLC 无任何关联，未获其授权或认可。
- 替换 `app.asar` 属于修改客户端文件的行为，可能违反 Antigravity 的服务条款，也可能在后续版本中失效或引发异常。**请自行评估并承担风险**，重要环境建议先备份。
- 替换后运行的界面资源由第三方社区构建（见 `ATTRIBUTION.md`），本项目不对其内容作担保。
- 本项目按 MIT 许可「按原样」提供，不附带任何明示或暗示的担保。

## 致谢

- [antigravity-cn-community/Antigravity-Chinese-Localization](https://github.com/antigravity-cn-community/Antigravity-Chinese-Localization)（MIT）— 中文界面
- [DDiabolous/gravmate](https://github.com/DDiabolous/gravmate)（Apache-2.0）— 宠物、配额与用量
- 以及所有向上游提交词条与补丁的贡献者

本仓库的编排脚本以 MIT 许可发布，详见 [LICENSE](LICENSE)，上游许可见 [ATTRIBUTION.md](ATTRIBUTION.md)。

---

## English

A thin orchestration script that gives Google Antigravity's desktop app a Chinese UI and optional UI enhancements (pet, quota rings, usage stats).

It ships **no binaries**: the app bundle is fetched at runtime from the upstream project's official GitHub Release, verified against the publisher's SHA-256, then swapped in. GravMate is installed via npm. Every install is backed up and can be rolled back with a single command.

Not affiliated with Google. Modifying the client may violate its terms of service — use at your own risk.