<p align="center"><img src="docs/images/logo.png" width="128" alt="Remapper"></p>

<h1 align="center">Remapper</h1>

<p align="center"><a href="README.md">English</a> · 中文</p>

<p align="center"><img src="docs/images/banner-zh.png" alt="Remapper，免费的 Mac 改键软件"></p>

<p align="center">
  <img src="docs/images/mouse.jpg" width="32%" alt="鼠标">
  <img src="docs/images/keyboard.jpg" width="32%" alt="键盘">
  <img src="docs/images/remote.jpg" width="32%" alt="遥控器">
</p>

## 关于 Remapper

**Remapper，免费的 Mac 改键软件。** 让闲着的按键都有用处。一个小巧的原生软件，管好鼠标、键盘和遥控器。

Remapper 是一个原生 Mac 软件，用来改变鼠标、键盘、遥控器上按键的作用。每个键的单击、双击、长按可以分别设一个动作，还能按应用使用不同配置。

- **现成的动作，不用写脚本**：复制、关标签、滚动、截屏、调音量。所有设备共用同一套动作。
- **单击、双击、长按**：一个键三种按法，各做各的事。双击多快算双击，由你来定。
- **自定义快捷键**：录下任意组合键，放到一个按键上。按一次就录好。
- **聚合键**：按一个键弹出小窗口，最多放 24 个选项。方向键选，确定键执行。
- **按应用配置**：设备会跟着前台应用换配置。没有专属配置的应用，就用全局配置。
- **按住说话**：按住按键，触发你自己输入法的语音键。Remapper 本身不做语音转文字。
- **组合动作**：把几步串起来：打开应用、等它显示、聚焦输入框、输入文字。然后按一个键全部执行。
- **备份和分享**：配置能导出成 JSON 文件，在另一台 Mac 上导入。
- **组合键触发**：带 ⌘、⌥、⌃、⇧ 的组合键，也能用来触发动作。
- **信号测试**：看按键发出了什么信号。记录只在内存里，不保存。
- **你的语言**：自带中文和英文，其他语言可以导入语言包。

需要 macOS 14 或更新，Apple 芯片和 Intel 都支持。

### 鼠标、键盘、遥控器

用蓝牙或 USB 连上电脑，再到 Remapper 里添加。没添加的设备不受影响。

**鼠标**：罗技 M720，侧键、拇指键、滚轮按下和左右推

![Remapper 鼠标设置界面](docs/images/ui-mouse-zh.jpg)

**键盘**：EK75 键盘，按键和旋钮，按住 Fn 还有第二套

![Remapper 键盘设置界面](docs/images/ui-keyboard-zh.jpg)

**遥控器**：小米蓝牙遥控器，全部 13 个键，包括电源键和语音键

![Remapper 遥控器设置界面](docs/images/ui-remote-zh.jpg)

其他鼠标和键盘没有设备图，用按键列表来设置。我们没有逐一测试，个别按键可能认不出来。产品名称归各自所有者，他们与 Remapper 没有关联。

**下载：** Remapper 完整版和测试版通过官网 **<https://remapper.app>** 下载。

## 关于本仓库：Remapper Lite

本仓库的代码是 **Remapper Lite**，也就是 **Mac App Store** 上的版本，功能比完整版少。

Remapper Lite 能做的：

- 把鼠标侧键、滚轮左右推、键盘组合键改成别的动作
- 单击、双击、长按分别设置动作
- 现成的动作，以及自己录的快捷键
- 带 ⌘、⌥、⌃、⇧ 的组合键也能触发动作
- 按应用配置，没有专属配置就用全局配置
- 配置导出 / 导入为 JSON
- 中文 / 英文界面

运行在 App Sandbox 里，只用公开接口（`CGEventTap`），需要「输入监控」和「辅助功能」权限。App Store 版免费，每份配置最多 3 个键；一次性内购后不限数量。

## 编译

需要 macOS 14+、Xcode 15+。

**Xcode：** 打开 `RemapperLite.xcodeproj`，在 Signing & Capabilities 里把 Team 换成你自己的（或者改 `project.yml` 里的 `DEVELOPMENT_TEAM` 后运行 `xcodegen generate`），选 Debug，⌘R。Scheme 已带上本地 StoreKit 配置 `RemapperLite.storekit`，内购可以在本机测试。

**命令行：**

```sh
./build-appstore.sh   # 生成 dist-appstore/Remapper Lite.app
```

脚本会在钥匙串里找证书：有 Apple Distribution 就打上架包，否则用 Apple Development，都没有就 ad-hoc 签名（只能本机运行）。本机凭据一律从环境变量读，不写进仓库：

| 变量 | 说明 |
| --- | --- |
| `PROFILE` | Mac App Store 描述文件路径（打上架包和 `upload-appstore.sh` 必填） |
| `SIGNING_KEYCHAIN` | 可选，存放上架证书私钥的单独钥匙串（`.keychain-db`） |
| `SIGNING_KEYCHAIN_PASS` / `SIGNING_KEYCHAIN_PASS_FILE` | 可选，上面那个钥匙串的密码，或存密码的文件 |
| `DEV_SIGN` | 可选，没有上架证书时用的开发证书名或 SHA-1 |
| `BUILD` | 构建号，默认 1 |

`upload-appstore.sh` 用 Xcode 里登录的 Apple 账号归档并上传到 App Store Connect，只有 App 的所有者需要。

其他：`python3 tools/lang.py` 检查界面里的中文是否都在 `assets/en.json` 里有英文。

如果分发自己编译的版本，请换成自己的 bundle id 和 Team。

## 许可证

[MIT](LICENSE) © 2026 HBB., Inc.
