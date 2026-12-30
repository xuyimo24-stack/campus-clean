# CampusClean · 校园电脑整理

**让大学生的电脑更有秩序，把空间留给学习与创作。**

<p align="center">
  <img src="macos/assets/icon-mac.png" width="112" alt="macOS icon"> &nbsp;&nbsp;
  <img src="windows/CampusClean-256.png" width="112" alt="Windows icon">
</p>

CampusClean 是适合大学生、设计专业学生与开发者的双平台离线磁盘管理工具。它不追求一键“清空电脑”，而是先让你看见磁盘上的大文件、重复文件和可审查的旧缓存，再决定处理哪些文件。无需账号、网络、AI 模型 API 或付费订阅。

## 下载与运行

| 平台 | 下载 | 使用方式 |
| --- | --- | --- |
| Windows 10 / 11 | [CampusClean-Windows.zip](downloads/CampusClean-Windows.zip) | 解压后双击 `Run.cmd` 便携运行，或按 [Windows 安装说明](windows/README.md) 安装开始菜单入口 |
| macOS 14+ · Apple Silicon | [CampusClean-mac-arm64-app.zip](downloads/CampusClean-mac-arm64-app.zip) | 本地 ad-hoc 签名的预览包，未获 Apple 公证；建议优先自行构建源码 |
| macOS 14+ · Apple Silicon / Intel | [CampusClean-mac-source.zip](downloads/CampusClean-mac-source.zip) | 使用 Xcode 命令行工具，按 [macOS 构建说明](macos/README.md) 运行 `./test.zsh` 和 `./build.zsh` |

下载包的 SHA256 摘要见 [SHA256SUMS](downloads/SHA256SUMS)。

## 适合学生的五个工作流

- **空间概览**：查找真正占用空间的大文件，梳理课程资料、下载目录与创作素材。
- **清理预览**：只列出可判断的过期候选，你选择并确认之后才处理；不在后台自行删除。
- **内容查重**：用大小、样本和完整 SHA256 核验重复文件；结果只供审阅，不会批量删除。
- **平台专属整理**：Windows 可将选中的系统盘下载文件迁往数据盘；macOS 可将普通文件校验归档至本地或 iCloud 目标目录。Mac 归档保留原件，不能直接释放源文件空间。
- **保护创作**：默认跳过常见工程、云占位、系统目录与链接，在检测到渲染或创作软件运行时限制高负载操作；支持自定义保护路径。

## 两个平台分别设计

| 功能 | Windows | macOS |
| --- | --- | --- |
| 原生界面 | WPF / Fluent 图标 | SwiftUI / 玻璃质感图标 |
| 清理策略 | 可验证隔离与恢复 | 过期开发缓存送入废纸篓 |
| 磁盘迁移 | 已选择的下载文件，经过哈希核验 | 校验普通文件归档副本，保留原件 |
| 内容查重 | SHA256，只读 | SHA256，只读 |
| 数据保护 | 保护规则、活跃进程、重解析点 | 保护规则、活跃进程、云占位、符号链接 |

## 安全与限制

- 这是早期 **v1.0 预览版**，已在 Windows 11 和 Apple Silicon Mac 上完成合成文件测试与界面验证，不代表所有型号或磁盘组合都已测试。
- 扫描范围和哈希预算是有限的，不会识别所有可能的垃圾文件。普通文件、作品、实验数据、软件、游戏存档和账号信息不能仅凭大小判断是否无用。
- 建议先备份，复核候选路径。隔离或移动到同盘废纸篓不等于立即释放磁盘空间；永久删除需由用户决定。Mac 的 iCloud 归档不代表云端已经同步。
- 无第三方服务调用。扫描、哈希、操作记录都在本机处理。公共电脑请遵守学校机房的管理规定。

## 项目结构

- [`windows/`](windows/) — Windows 原生 WPF / PowerShell 应用、测试、安装脚本、图标。
- [`macos/`](macos/) — SwiftUI 应用、核心逻辑、安全测试、构建脚本、图标。
- [`downloads/`](downloads/) — 可下载预览包、源码包与校验摘要。

欢迎在 Issues 提出兼容性问题和建议；请勿上传个人文件、真实路径、账号或未脱敏日志。源码在 GitHub 公开，尚未指定开源许可证。
