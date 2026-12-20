<div align="center">
  <img src="docs/images/icon.png" width="128" alt="">
  <h1>WindRunner</h1>
  <p>小巧、开源的 macOS 窗口管理工具，不必把整台 Mac 的控制权交给它。</p>
  <p><a href="README.md">English</a> · 简体中文</p>
</div>

WindRunner 可以用快捷键、菜单栏，或把窗口拖到屏幕边缘来排列窗口。

窗口管理工具通常需要“辅助功能”权限，而这个权限也允许 App 读取和控制其他 App 的窗口。在 WindRunner 里，它是可选的。你可以选择用哪种方式移动窗口：

| | 快捷指令模式（默认） | 辅助功能模式 |
|---|---|---|
| **原理** | 通过苹果“快捷指令”里的一个辅助指令移动窗口 | 直接移动窗口 |
| **所需权限** | 自动化，仅限控制 *Shortcuts Events* | 辅助功能 |
| **速度** | 约 0.2–0.3 秒，偶尔约 1 秒 | 不到 0.1 秒 |
| **适合** | 不想授予辅助功能权限 | 更看重速度 |

两种模式功能相同，可以随时切换。无论哪种模式，WindRunner 都不录屏、不监听打字，也不会在后台联网。详见[权限与隐私](docs/permissions.md)（英文）。

> [!NOTE]
> WindRunner 目前是预览版，两种模式都已在 macOS 27.3 和双显示器上测试过。如果在你的系统版本或设备上有问题，欢迎[反馈](https://github.com/TolemyW/windrunner/issues)。

## 功能

- **布局**：半屏、四分之一、三分之一、三分之二、居中和最大化
- **多显示器**：把窗口移到另一块屏幕并保留布局；接上显示器即可使用，无需设置
- **连按跨屏**：窗口已在左（右）半屏时再按一次，继续移到相邻屏幕
- **拖拽吸附**：把窗口拖到屏幕边缘或角落，带预览（默认关闭）
- **可调布局**：在显示器示意图上拖动，或输入百分比来调整任意布局，随时可以恢复默认
- **自定义命令**：添加自己的布局，并设置快捷键
- **还原**：恢复窗口原来的大小和位置
- **忽略 App**：不处理指定的 App，并把快捷键留给它们使用
- **窗口间距**：可选择屏幕边缘是否留空
- **命令行**：在脚本里运行任意命令

## 安装

需要 macOS 14 或更高版本，支持 Apple 芯片和 Intel。

1. 在 [Releases](https://github.com/TolemyW/windrunner/releases) 下载最新的 `WindRunner-….dmg`，打开后把 WindRunner 拖到“应用程序”。同一个 app 也有 `.zip` 版本。
2. 打开 App。它没有经过苹果公证，首次打开会被 macOS 拦截。请到“系统设置 › 隐私与安全性”，点击“仍要打开”。

首次启动会自动打开设置窗口，界面目前只有英文。更新时，在 General 设置页点击 **Check for Updates**，再用新下载的 App 替换旧的。设置会保留，但 macOS 可能会重新询问权限。

### 从源码编译

需要 Xcode 16 或更高版本。

```sh
git clone https://github.com/TolemyW/windrunner.git
cd windrunner
make install        # 编译并复制到 /Applications
open /Applications/WindRunner.app
```

### 设置快捷指令模式

General 设置页会引导你完成两步：

1. 点击 **Add…**，WindRunner 会生成辅助指令，并在“快捷指令”里打开。在那里点击“添加快捷指令”，名称保持 `WindRunner` 不变。
2. 回到 WindRunner，它会自动检查；也可以点击 **Check**。macOS 会询问是否允许控制 *Shortcuts Events*，点击“允许”。

<p align="center"><img src="docs/images/general.png" width="680" alt="General 设置页，显示两种控制模式和设置步骤"></p>

添加时需要联网，因为 macOS 只导入经苹果签名的快捷指令。

### 设置辅助功能模式

1. 在 **Settings › General** 里，选择 **Accessibility**。
2. 点击 **Request…**，按系统提示操作。如果没有弹出提示，点击 **System Settings**，在系统设置里允许 WindRunner。

macOS 27.3 及以上可以只对选定的 App 授权。WindRunner 对这些 App 有效；用于其他 App 时会再请求授权。

## 默认快捷键

| 快捷键 | 命令 |
|---|---|
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>←</kbd> / <kbd>→</kbd> | 左半屏或右半屏；连按移到相邻屏幕 |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>↑</kbd> | 最大化 |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>↓</kbd> | 居中，占屏幕的 83% |
| <kbd>⌃</kbd><kbd>⌘</kbd><kbd>←</kbd> / <kbd>→</kbd> | 上一块或下一块显示器，保留布局 |

在 **Settings › Commands** 里可以修改快捷键、调整布局大小，也可以给其他布局设置快捷键。

拖拽吸附的区域、命令行用法和常见问题，见[英文 README](README.md#drag-to-snap)。

## 参与贡献

欢迎提交问题和 Pull Request，请先阅读 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 许可证

[Apache License 2.0](LICENSE)。WindRunner 是独立项目，与苹果及其他窗口管理工具均无关联。
