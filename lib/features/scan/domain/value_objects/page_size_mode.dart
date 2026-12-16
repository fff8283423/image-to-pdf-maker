enum PageSizeMode {
  fit,
  a4,
  letter,
  legal,
}

extension PageSizeModeExtension on PageSizeMode {
  String get displayName {
    switch (this) {
      case PageSizeMode.fit:
        return '适应图片大小';
      case PageSizeMode.a4:
        return 'A4';
      case PageSizeMode.letter:
        return 'Letter 纸张';
      case PageSizeMode.legal:
        return 'Legal 纸张';
    }
  }
}