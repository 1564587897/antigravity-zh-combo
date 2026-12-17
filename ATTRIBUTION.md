# 上游项目与许可

本项目（`antigravity-zh-combo`）只是编排脚本：不含任何 Google 二进制文件，也不复制上游代码。
运行时从下列项目的官方发布渠道获取内容，并自行校验哈希。

## 1. Google Antigravity

- 性质：Google LLC 的专有软件
- 来源：https://antigravity.google
- 本仓库**不包含、不分发**其任何文件。脚本只读取本机已安装的客户端版本号，并在你本机做文件替换。

## 2. Antigravity-Chinese-Localization（中文界面）

- 仓库：https://github.com/antigravity-cn-community/Antigravity-Chinese-Localization
- 许可：MIT
- 用途：提供完整中文界面的 `app.asar`
- 获取方式：脚本按 `v<客户端版本>` 查询其 GitHub Release，下载 `app.asar` 与 `SHA256SUMS.txt`，本地比对 SHA-256 后才替换

## 3. GravMate（宠物、配额环、用量统计）

- 仓库：https://github.com/DDiabolous/gravmate
- 许可：Apache-2.0
- 用途：界面增强与用量显示
- 获取方式：使用 `npm install -g gravmate`，再由脚本调用 `gravmate apply`
- 说明：GravMate 的应用补丁要打在中文包之上，顺序不能反，脚本已按此顺序执行

## 顺序为什么重要

中文包是**整包替换** `app.asar`；GravMate 是**在现有包上打补丁**。
先打 GravMate 再换中文包，等于把 GravMate 的补丁覆盖掉，宠物和配额就没了。
所以脚本固定执行：替换中文包 → 再 `gravmate apply`。

## 如果你要二次开发

- 沿用上游许可：改动中文包内容需遵守 MIT，改动 GravMate 需遵守 Apache-2.0（保留 NOTICE）
- 不要把你本机改好的 `app.asar` 提交进仓库——那是 Google 的衍生文件，会造成版权问题
- 版本号必须严格匹配：上游只发布与客户端版本一一对应的包，跨版本替换会导致白屏