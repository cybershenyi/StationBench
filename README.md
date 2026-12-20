<p align="center"><img src="UI/StationBench.png" width="112" alt="StationBench"></p>

# StationBench

在 Mac 上用同一份 PSD，对比 Patchy Station、PhotoCraft Station 和 Adobe Photoshop 的六项操作耗时。可以只选一个应用，也可以轮换对比。支持演示模式、历史记录、CSV 明细和 HTML 报告。

## 使用

1. 将 StationBench 与两款 Station 应用放在同一目录，或点应用名旁的文件夹选择程序。Photoshop 由 macOS 识别，需要单独安装。首次使用可能需要允许自动化控制。
2. 使用内置的四层「日落山谷」样本，或点击「选择 PSD…」打开自己的 RGB 8 位 PSD。暂不支持 PSB。测试会创建本地临时副本，原文件不参与写入。StationBench 不上传文件。
3. 选择 1、3 或 5 轮，保存正在编辑的文件后开始。测试期间不要操作测试文档或在独立测试实例内打开其他文件。
4. 对比相同机器、相同样本、相同应用版本的结果。自选文件在报告中标为 Custom PSD，不记录原文件名。分享报告前请核对设备信息和错误信息。

## 如何计时

按顺序打开 PSD、双三次缩放至原宽高的 75%（四舍五入到像素）、另存 PSD、拼合图像、应用 8 px 高斯模糊、导出 PNG。准备文件、启动程序和输出校验不计时。每轮轮换应用顺序，取各项的中位数再相加。各项单位为毫秒，越小越好。

检查输出 PSD 尺寸和 PNG 解码、尺寸，内置样本额外验证 PSD 保留四层。自选文件不强制图层数量，校验不保证渲染逐像素一致。Patchy Station 使用后台脚本，PhotoCraft Station 通过本机回环接口控制独立实例，Photoshop 使用应用内脚本。接口调度、颜色设置、缓存和编码差异都会影响结果。本项目为独立工具，与 PugetBench 无关联。

## 从源码构建

需要 macOS 14 或更高版本和 Xcode Command Line Tools。在项目根目录执行以下命令。

```sh
./build.sh
open build/StationBench.app
```

默认使用本机临时签名。设置环境变量 `SIGN_IDENTITY` 可指定自己的 Developer ID Application 证书并添加时间戳。构建脚本不含公证或发布操作。

## 许可

[MIT](LICENSE)。各被测应用需另行获取。
