# Codex IAB Repair

在 Windows 版 Codex 里，右侧浏览器能显示网页，但当前聊天可能只发现 `mcpapps`，选择 `iab` 时出现 `Browser is not available: iab`。这个技能帮助定位问题，并处理用户数据迁移后仍通过目录联接读取配置的情况。

## 安装

下载并解压仓库，把 `skills/codex-iab-repair` 整个文件夹复制到 Codex 的用户技能目录。已设置 `CODEX_HOME` 时使用其下的 `skills`；使用默认目录时放在 `~/.codex/skills`。在 Codex 重新发现技能后，输入：

> 使用 $codex-iab-repair 检查内置浏览器。如果需要重启，先告诉我。修好后请在当前聊天打开一个公开网页，读回标题和正文。

## 只检查目录

在解压后的仓库根目录运行 Windows PowerShell 或 PowerShell 7：

```powershell
.\skills\codex-iab-repair\scripts\Resolve-IabHome.ps1
```

默认模式在本机只读运行，输出状态和原因。只有显式使用 `-Apply` 且脚本核实适用条件时才会写入当前用户的环境变量。脚本使用 Windows 自带组件，无网络请求、遥测、API 密钥或付费依赖。[修复步骤与撤销方法](skills/codex-iab-repair/SKILL.md)

## 许可

免费使用、修改、再分发和商用，分发时保留版权和许可声明。此项目是社区技能，Codex 服务本身遵循用户已有的服务条款。[MIT License](LICENSE)
