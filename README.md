# 随手查词 · LookupBar

**查词、换算、计算，随手即得。**

*Words, units, and calculations at your fingertips.*

一个 macOS 菜单栏查询工具。按 **⌥ D** 呼出，输入词语、带单位的数字或算式，按 **Esc** 回到原来的应用。

![随手查词浮窗](docs/quick-look.jpg)

## 快速体验

| 输入 | 用途 |
| --- | --- |
| `海阔天空`、`serendipity` | 查询本机词典，查看释义或朗读 |
| `150 磅` | 同时显示千克、斤等换算结果 |
| `150 磅转公斤`、`5 km to mi` | 指定目标单位 |
| `72°F` | 换算成摄氏度和开尔文 |
| `(128 + 72) × 85%` | 计算含括号和百分数的表达式 |
| `100 USD to CNY` | 按注明日期的参考汇率估算 |

支持 12 类共 99 个单位、30 种货币。百分号表示除以 100。计算和汇率换算存在舍入，适合日常估算。

## 从源码运行

需要 macOS 14 或更高版本，以及包含 macOS SDK 的完整 Xcode。首次启动 Xcode 时按提示完成组件安装。工程使用 Swift、AppKit 和 SwiftUI，无第三方代码依赖。

可直接[下载源码](https://github.com/xingyuanyinyou/LookupBar/archive/refs/heads/main.zip)并解压，或用 Git 克隆仓库。

```bash
git clone https://github.com/xingyuanyinyou/LookupBar.git
cd LookupBar
```

在项目根目录运行以下命令，可在本机生成 Apple 芯片和 Intel 双架构的应用。构建脚本使用本地临时签名，无需付费开发者团队。

```bash
bash test.sh
bash build.sh
open "build/DerivedData/Build/Products/Release/随手查词.app"
```

也可以打开 `LookupBar.xcodeproj`，选择 `LookupBar` 和 `My Mac`，按 ⌘R 运行。若已有同名应用正在运行，先从菜单栏退出，避免快捷键冲突。自用时可将编译好的应用移到“应用程序”目录。

## 使用

- **⌥ D** 呼出或收起窗口。若按键已占用，请查看浮窗底部显示的组合，或在“设置与快捷键”里更改。
- **⌘ L** 选中当前输入，**⌘ D** 切换收藏，**⌘ ,** 打开偏好设置。
- **⌘ ↩** 复制首项结果或打开系统词典，也可以点击任一换算结果复制。
- 在支持 macOS 服务的应用中，选中文字后打开“服务”，选择“用随手查词查询”。
- 查不到释义时，在系统《词典》的设置中启用所需的汉语、成语或英汉词库，并等待下载完成。不同 Mac 上显示的词条可能不同。

![温度换算](docs/units.jpg)

## 隐私和数据

收藏与偏好保存在本机。历史记录默认关闭，开启后最多保存最近 50 条，可在“历史”栏目删除。只在主动更新汇率时请求整张参考汇率表，查询词、金额和币种不随请求发送。详见[隐私说明](PRIVACY.md)和[数据来源](NOTICE.md)。

## 代码结构

| 路径 | 职责 |
| --- | --- |
| `Sources/main.swift` | 菜单栏、全局快捷键、词典、系统服务、查询分发 |
| `Sources/Desk.swift` | 设置、收藏、历史和汇率更新 |
| `Sources/ResultView.swift` | 浮窗示例及换算结果行 |
| `Sources/Convert.swift` | 单位表、别名、温度偏移和换算逻辑 |
| `Sources/Calculator.swift` | 算式解析与求值 |
| `Sources/Rates.swift` | 参考汇率解析、缓存和折算 |
| `Tests/main.swift` | 可离线运行的回归测试 |

## 开源许可

本项目的原创代码和文档采用 [MIT 许可证](LICENSE)。欢迎使用、修改和分发，也可以用于商业项目。分发软件副本或其中的实质性部分时，请保留版权声明和许可声明。

内置的欧洲中央银行参考汇率数据遵循其来源条款，详见[数据来源与使用范围](NOTICE.md)。
