enum CompressionLevel {
  none, // Original quality
  high, // 90% quality
  medium, // 80% quality
  low, // 65% quality
  minimal // 50% quality
}

extension CompressionLevelExtension on CompressionLevel {
  int get quality {
    switch (this) {
      case CompressionLevel.none:
        return 100;
      case CompressionLevel.high:
        return 90;
      case CompressionLevel.medium:
        return 80;
      case CompressionLevel.low:
        return 65;
      case CompressionLevel.minimal:
        return 50;
    }
  }

  String getDescription() {
    switch (this) {
      case CompressionLevel.none:
        return '不压缩（100%）';
      case CompressionLevel.high:
        return '高质量（90%），压缩较小';
      case CompressionLevel.medium:
        return '中等质量（80%），压缩适中';
      case CompressionLevel.low:
        return '低质量（65%），压缩较强';
      case CompressionLevel.minimal:
        return '最小质量（50%），最大压缩';
    }
  }

  String get displayName {
    switch (this) {
      case CompressionLevel.none:
        return '不压缩';
      case CompressionLevel.high:
        return '高';
      case CompressionLevel.medium:
        return '中';
      case CompressionLevel.low:
        return '低';
      case CompressionLevel.minimal:
        return '最小';
    }
  }
}
