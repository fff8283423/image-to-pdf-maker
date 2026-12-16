/// 应用级常量
class AppConstants {
  AppConstants._();

  // 应用信息
  static const String appName = '图片转PDF';
  static const String appVersion = '1.0.0';
  static const String appTagline = '选图拍照 · 一键成册';

  // 存储（应用私有文件库）
  static const String pdfDirectoryName = 'ImageToPdf';
  static const String pdfSubdirectory = 'PDF';
  static const String imagesSubdirectory = '图片';

  /// 公共下载目录下的子目录：Download/PDFMaker
  static const String downloadsSubdirectory = 'PDFMaker';

  // 文件命名
  static const String defaultScanName = '未命名扫描';
  static const String pdfExtension = '.pdf';
  static const String jpegExtension = '.jpg';
  static const String pngExtension = '.png';

  // 默认值
  static const int defaultCompressionQuality = 80;
  static const Duration defaultTempCleanupPeriod = Duration(days: 30);

  // 页面图片最大边长（约 A4 300dpi 级别），超过则等比缩小以控制内存与体积
  static const int maxPdfImageEdge = 2480;

  // UI
  static const double defaultBorderRadius = 12.0;
  static const double defaultElevation = 2.0;

  // 法律文本
  static const String privacyPolicyText = '''
最后更新：2026年12月16日

「图片转PDF」隐私政策

本应用是一款完全离线运行的本地工具，用于将手机相册中的图片或即时拍摄的照片生成 PDF 文档。

- 不收集任何个人信息：本应用不申请网络权限，不会上传、收集或共享你的任何数据。
- 本地存储：你选择或拍摄的图片仅在本机临时处理，生成的 PDF 保存在本机。
- 权限用途：相机权限仅用于拍摄待转换的照片；相册访问仅用于选择待转换的图片。
- 卸载应用会清除应用私有目录中的文件（已导出到“下载/PDFMaker”的 PDF 除外）。

如对本政策有疑问，请通过应用商店或分发渠道反馈。
''';

  static const String termsAndConditionsText = '''
最后更新：2026年12月16日

「图片转PDF」使用条款

1. 本应用按“现状”提供，用于将图片或照片转换为 PDF 文档。
2. 请确保你对所处理的内容拥有合法使用权，不得用于侵犯他人权益的用途。
3. 应用内所有处理均在本机完成，请自行妥善备份生成的 PDF 文件。
4. 在法律允许的最大范围内，开发者不对因使用本应用造成的数据丢失或其它损失承担责任。

继续使用本应用即表示你同意以上条款。
''';
}
