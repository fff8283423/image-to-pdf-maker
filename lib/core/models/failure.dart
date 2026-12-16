import 'package:dartz/dartz.dart';

/// Base class for all failures
abstract class Failure {
  final String message;
  final int? code;
  final String? userFriendlyMessage;
  final String? recoverySuggestion;

  const Failure(
    this.message, {
    this.code,
    this.userFriendlyMessage,
    this.recoverySuggestion,
  });

  @override
  String toString() => '错误：$message';

  /// Get the user-friendly message, falling back to the technical message
  String get displayMessage => userFriendlyMessage ?? message;
}

/// Generic failure for unexpected errors
class UnexpectedFailure extends Failure {
  const UnexpectedFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = '发生了意外错误',
    super.recoverySuggestion = '请重试；若问题仍然存在，请重启应用。',
  });
}

/// Failure for network-related errors
class NetworkFailure extends Failure {
  const NetworkFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = '发生网络错误',
    super.recoverySuggestion = '请检查网络连接后重试',
  });
}

/// Failure for file system operations
class FileSystemFailure extends Failure {
  const FileSystemFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = '文件操作失败',
    super.recoverySuggestion = '请确认存储空间充足且已授予相关权限',
  });
}

/// Failure for validation errors
class ValidationFailure extends Failure {
  const ValidationFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = '输入无效',
    super.recoverySuggestion = '请检查输入后重试',
  });
}

/// Failure for camera operations
class CameraFailure extends Failure {
  const CameraFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = '相机出错',
    super.recoverySuggestion = '请检查相机权限后重试',
  });
}

/// Failure for OCR operations
class OcrFailure extends Failure {
  const OcrFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = '文字识别失败',
    super.recoverySuggestion = '请确保图片清晰、光线充足',
  });
}

/// Failure for image processing
class ImageProcessingFailure extends Failure {
  const ImageProcessingFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = '图片处理失败',
    super.recoverySuggestion = '请尝试其他图片或格式',
  });
}

/// Failure for PDF operations
class PdfFailure extends Failure {
  const PdfFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = 'PDF 操作失败',
    super.recoverySuggestion = 'PDF 文件可能已损坏或格式不受支持',
  });
}

/// Failure for settings operations
class SettingsFailure extends Failure {
  const SettingsFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = '设置出错',
    super.recoverySuggestion = '请尝试重置设置或重启应用',
  });
}

/// Failure for cache operations
class CacheFailure extends Failure {
  const CacheFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = '缓存出错',
    super.recoverySuggestion = '请清理应用缓存后重试',
  });
}

/// Failure for permission issues
class PermissionFailure extends Failure {
  const PermissionFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = '权限被拒绝',
    super.recoverySuggestion = '请在系统设置中授予所需权限',
  });
}

/// Failure for storage issues
class StorageFailure extends Failure {
  const StorageFailure(
    super.message, {
    super.code,
    super.userFriendlyMessage = '存储出错',
    super.recoverySuggestion = '请检查存储空间与相关权限',
  });
}

/// Type alias for Either with Failure
typedef EitherFailure<T> = Either<Failure, T>;
