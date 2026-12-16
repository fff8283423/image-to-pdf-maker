# 图片转PDF（Image to PDF Maker）

一个完全离线的 Android 小工具：从相册选择图片或直接拍照，生成 **一个多页 PDF** 或 **每张图片各一个 PDF**。

> 基于开源项目 [PaperWise](https://github.com/prateek54353/PaperWise)（MIT License，Copyright (c) 2025 Prateek）改造，保留其 MIT 许可与版权声明。

## 功能

- **图片来源**：相册多选、应用内拍照（连续拍摄多页、可重拍/删除）
- **生成前编辑**：拖动排序、自由裁剪 / 系统裁剪、旋转、滤镜（原图 / 自动 / 灰度 / 黑白等）、撤销/重做
- **两种输出方式**（扫描页底部切换）：
  - 「合并为 1 个 PDF」：所有图片按当前顺序合成一个多页 PDF
  - 「每张各 1 个 PDF」：每张图片单独生成一个 PDF，文件名自动加 `_01`、`_02`…
- **页面设置**：默认 A4 竖版（图片等比居中、无边距），可切换 Letter / Legal / 适应图片大小
- **保存位置**：
  - 手机公共下载目录 `Download/PDFMaker/`（Android 10+ 通过 MediaStore 写入，无需存储权限；Android 9 及以下需授予存储权限）
  - 应用内文件库（应用私有目录，App 内「首页 / 文件」可直接查看、重命名、合并、拆分、分享）
- **完成后的操作**：查看文件列表、打开、分享（多个文件可一次「分享全部」）
- **隐私**：不申请网络权限（Manifest 中已移除 INTERNET，包括插件声明的），不收集任何数据，全程本机处理
- **界面**：全中文；深色/浅色/纯黑主题；压缩质量可选
- **安全处理**：自动校正 EXIF 方向；超大图按长边 2480px 等比降采样，避免内存溢出

## 安装包获取

代码推送到 GitHub 后，`.github/workflows/android-apk.yml` 会自动：

1. 使用 Flutter 3.32.8 + JDK 17 执行 `flutter build apk --release`
2. 把 `app-release.apk` 上传为 Actions Artifact
3. 在 Releases 发布 `v1.0.0-build.<运行号>` 并附带 APK（手机浏览器可直接下载安装）

> 当前工作流输出的 APK 使用 **debug 签名**（`build.gradle.kts` 在未配置正式 keystore 时回退到 debug 签名），适合自用直接安装；如需长期升级/上架，请配置正式签名（见下）。

## 推送到 GitHub 触发云构建

1. 在 GitHub 网页新建一个空仓库，例如 `image-to-pdf-maker`（建议 Public，Releases 下载无需登录）。
2. 在本目录执行：

```bash
bash publish.sh https://github.com/<你的GitHub用户名>/image-to-pdf-maker.git
```

脚本会提交本地改动并推送到 `main`，随后在仓库的 **Actions** 页面可看到 `Build Android APK` 运行；完成后到 **Releases** 下载 APK。

## 本地构建（可选）

环境：Flutter `3.32.8`、JDK 17、Android SDK（compileSdk 36）。

```bash
flutter pub get
flutter build apk --release
# 产物：build/app/outputs/flutter-apk/app-release.apk
```

正式签名（可选）：设置环境变量 `STORE_FILE`、`STORE_PASSWORD`、`KEY_ALIAS`、`KEY_PASSWORD` 后重新构建，`build.gradle.kts` 会自动启用 release 签名配置。

## 目录结构

```
lib/
  main.dart                     入口（含首次使用引导）
  core/                         常量、主题、权限、下载导出桥接等
  features/
    scan/                       扫描/选图页、相机拍摄、裁剪、滤镜
    library/                    PDF 生成服务（pdf_service.dart）、文件库、合并/拆分/预览
    settings/                   设置、关于、隐私政策与用户协议
android/                        Android 工程（applicationId: com.imagetopdf.maker）
  .../kotlin/com/imagetopdf/maker/MainActivity.kt    MediaStore 导出到 Download/PDFMaker
test/                           单元/组件测试
.github/workflows/android-apk.yml   GitHub Actions 构建与发布
```

## 与上游 PaperWise 的主要差异

- 更名「图片转PDF」、新图标、包名 `com.imagetopdf.maker`、版本 `1.0.0`
- 全部界面中文化
- 移除联网更新检查、Discord/Telegram 等社区外链与相关依赖（`http`、`url_launcher`）
- 移除 INTERNET 权限（含插件合并清单中的声明）
- 新增「合并为 1 个 / 每张各 1 个」两种输出模式与批量结果弹窗
- 新增导出到公共下载目录 `Download/PDFMaker/`（MediaStore，Android 10+ 免权限）
- PDF 生成时自动校正 EXIF 方向并降采样大图
- 精简为仅 Android 平台与单一构建工作流

## 已知限制

- 仅支持 Android（minSdk 跟随 Flutter 默认值，目标 SDK 35）
- 未内置 OCR 文字识别
- 未实现「长按分组生成多组 PDF」（当前为全部合并 / 逐张独立两种模式）
- 首次云端构建的静态检查与测试为「非阻塞」步骤，用于先产出 APK；日志中的告警可在 Actions 中查看

## 许可

MIT License，见 [LICENSE](LICENSE)。原项目版权：Copyright (c) 2025 Prateek（PaperWise）。
