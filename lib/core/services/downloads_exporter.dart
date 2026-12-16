import 'dart:io';

import 'package:flutter/services.dart';

/// 将应用内生成的 PDF 导出到手机公共下载目录 `Download/PDFMaker/`。
class DownloadsExporter {
  DownloadsExporter._();

  static const MethodChannel _channel =
      MethodChannel('com.imagetopdf.maker/downloads');

  /// 返回展示用保存路径（如 `Download/PDFMaker/扫描_xxx.pdf`）；失败返回 null。
  static Future<String?> export(File file, String fileName) async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('savePdf', {
        'sourcePath': file.path,
        'fileName': fileName,
      });
    } catch (_) {
      return null;
    }
  }
}
