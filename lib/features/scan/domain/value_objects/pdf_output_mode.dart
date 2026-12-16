/// 图片生成 PDF 的输出方式
enum PdfOutputMode {
  /// 所有图片合并为一个多页 PDF
  single,

  /// 每张图片各生成一个 PDF
  separate,
}

extension PdfOutputModeExtension on PdfOutputMode {
  String get displayName {
    switch (this) {
      case PdfOutputMode.single:
        return '合并为 1 个 PDF';
      case PdfOutputMode.separate:
        return '每张各 1 个 PDF';
    }
  }

  String get description {
    switch (this) {
      case PdfOutputMode.single:
        return '所有图片按当前顺序合成一个多页 PDF';
      case PdfOutputMode.separate:
        return '每张图片单独生成一个 PDF，文件名按序号区分';
    }
  }
}
