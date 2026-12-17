import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'package:paperwise_pdf_maker/core/constants/app_constants.dart';
import 'package:paperwise_pdf_maker/core/services/downloads_exporter.dart';
import 'package:paperwise_pdf_maker/core/utils/scan_enhancer.dart';
import 'package:paperwise_pdf_maker/features/library/data/services/library_paths.dart';
import 'package:paperwise_pdf_maker/features/scan/domain/value_objects/page_size_mode.dart';
import 'package:paperwise_pdf_maker/features/scan/domain/value_objects/pdf_output_mode.dart';

/// 一次生成任务的结果（可能包含 1 个或多个 PDF）。
class PdfBatchResult {
  const PdfBatchResult({
    required this.files,
    required this.fileNames,
    required this.exportedPaths,
  });

  /// 应用内文件库中的文件
  final List<File> files;

  /// 文件名（含 .pdf）
  final List<String> fileNames;

  /// 已成功导出到公共下载目录的路径（如 `Download/PDFMaker/xxx.pdf`）
  final List<String> exportedPaths;

  int get count => files.length;
}

class PDFService {
  /// 获取默认的 PDF 文件库目录
  Future<String> getDefaultPdfDirectory() async {
    final pdfDir = await LibraryPaths.pdfRoot();
    if (!await pdfDir.exists()) {
      await pdfDir.create(recursive: true);
    }
    return pdfDir.path;
  }

  /// 获取图片临时保存目录
  Future<String> getDefaultImageDirectory() async {
    final documentsDir = await getApplicationDocumentsDirectory();
    final imageDir = Directory(path.join(
      documentsDir.path,
      AppConstants.pdfDirectoryName,
      AppConstants.imagesSubdirectory,
    ));
    if (!await imageDir.exists()) {
      await imageDir.create(recursive: true);
    }
    return imageDir.path;
  }

  /// 对图片做 EXIF 方向校正、超大图降采样、增强扫描处理并统一转为 JPEG 字节。
  ///
  /// 处理在后台 isolate 中完成，避免大图循环阻塞界面。
  Future<Uint8List> _prepareImageBytes(
    File image, {
    ScanEnhanceMode enhanceMode = ScanEnhanceMode.enhanced,
  }) async {
    try {
      final prepared = await compute(
        _prepareImageBytesTask,
        _PrepareImageArgs(
          path: image.path,
          maxEdge: AppConstants.maxPdfImageEdge,
          enhanceMode: enhanceMode,
        ),
      );
      if (prepared != null && prepared.isNotEmpty) return prepared;
      return await image.readAsBytes();
    } catch (e) {
      debugPrint('图片预处理失败，使用原始字节: $e');
      return image.readAsBytes();
    }
  }

  PdfPageFormat _formatFor(PageSizeMode mode, pw.MemoryImage image) {
    switch (mode) {
      case PageSizeMode.fit:
        return PdfPageFormat(
          image.width!.toDouble(),
          image.height!.toDouble(),
          marginAll: 0,
        );
      case PageSizeMode.a4:
        return PdfPageFormat.a4;
      case PageSizeMode.letter:
        return PdfPageFormat.letter;
      case PageSizeMode.legal:
        return PdfPageFormat.legal;
    }
  }

  /// 将若干图片渲染为 PDF 字节流。
  Future<Uint8List> buildPdfBytes(
    List<File> images, {
    PageSizeMode pageSizeMode = PageSizeMode.a4,
    ScanEnhanceMode enhanceMode = ScanEnhanceMode.enhanced,
    void Function(String status, double? progress)? onProgress,
    double progressStart = 0,
    double progressSpan = 1,
  }) async {
    final pdf = pw.Document();

    for (var index = 0; index < images.length; index++) {
      final image = images[index];
      final prepared = await _prepareImageBytes(image, enhanceMode: enhanceMode);
      final pdfImage = pw.MemoryImage(prepared);
      final pageFormat = _formatFor(pageSizeMode, pdfImage);

      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: const pw.EdgeInsets.all(0),
          build: (context) => pw.Center(
            child: pw.Image(
              pdfImage,
              fit: pw.BoxFit.contain,
            ),
          ),
        ),
      );

      if (images.length > 1) {
        onProgress?.call(
          '正在处理第 ${index + 1}/${images.length} 张图片…',
          progressStart + progressSpan * 0.8 * (index + 1) / images.length,
        );
      }
    }

    onProgress?.call('正在生成 PDF…', progressStart + progressSpan * 0.9);
    final bytes = await pdf.save();
    return Uint8List.fromList(bytes);
  }

  /// 生成 PDF 并保存到应用内文件库（单个文件）。
  Future<File> createPdfFromImages(
    List<File> images,
    String fileName, {
    PageSizeMode pageSizeMode = PageSizeMode.a4,
    String folderRelative = '',
    void Function(String status, double? progress)? onProgress,
  }) async {
    try {
      final bytes = await buildPdfBytes(
        images,
        pageSizeMode: pageSizeMode,
        onProgress: onProgress,
      );
      onProgress?.call('正在保存…', 0.95);
      final fs = await LibraryPaths.createFileSystem();
      final sanitizedFileName = fileName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
      final file = await fs.saveBytes(
        bytes,
        sanitizedFileName,
        folderRelative: folderRelative,
      );
      onProgress?.call('生成完成', 1);
      return file;
    } catch (e) {
      debugPrint('生成 PDF 出错: $e');
      rethrow;
    }
  }

  /// 按 [outputMode] 生成 PDF：
  /// - [PdfOutputMode.single]：所有图片合并为一个多页 PDF
  /// - [PdfOutputMode.separate]：每张图片各生成一个 PDF（文件名追加 _01、_02…）
  ///
  /// 文件先写入应用内文件库，再尝试导出到公共下载目录 `Download/PDFMaker/`。
  Future<PdfBatchResult> createPdfsFromImages(
    List<File> images, {
    required String baseName,
    required PdfOutputMode outputMode,
    PageSizeMode pageSizeMode = PageSizeMode.a4,
    ScanEnhanceMode enhanceMode = ScanEnhanceMode.enhanced,
    String folderRelative = '',
    void Function(String status, double? progress)? onProgress,
  }) async {
    if (images.isEmpty) {
      throw ArgumentError('没有可转换的图片');
    }

    final fs = await LibraryPaths.createFileSystem();
    final files = <File>[];
    final fileNames = <String>[];
    final exportedPaths = <String>[];

    // 1. 先在内存中构建所有 PDF 字节，避免中途失败留下不完整结果
    final List<Uint8List> builtBytes = [];
    if (outputMode == PdfOutputMode.single) {
      builtBytes.add(await buildPdfBytes(
        images,
        pageSizeMode: pageSizeMode,
        enhanceMode: enhanceMode,
        onProgress: onProgress,
      ));
    } else {
      for (var i = 0; i < images.length; i++) {
        final start = i / images.length;
        final span = 1 / images.length;
        builtBytes.add(await buildPdfBytes(
          [images[i]],
          pageSizeMode: pageSizeMode,
          enhanceMode: enhanceMode,
          onProgress: (status, progress) {
            onProgress?.call(
              '正在生成第 ${i + 1}/${images.length} 个 PDF…',
              start + span * (progress ?? 0),
            );
          },
          progressStart: start,
          progressSpan: span,
        ));
      }
    }

    // 2. 保存到应用内文件库
    onProgress?.call('正在保存文件…', 0.92);
    for (var i = 0; i < builtBytes.length; i++) {
      final String name;
      if (outputMode == PdfOutputMode.single) {
        name = '$baseName.pdf';
      } else {
        final index = (i + 1).toString().padLeft(2, '0');
        name = '${baseName}_$index.pdf';
      }
      final sanitized = name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
      final file = await fs.saveBytes(
        builtBytes[i],
        sanitized,
        folderRelative: folderRelative,
      );
      files.add(file);
      fileNames.add(path.basename(file.path));
    }

    // 3. 导出到公共下载目录（失败不影响应用内文件库结果）
    onProgress?.call('正在导出到“下载”目录…', 0.97);
    for (var i = 0; i < files.length; i++) {
      final exported =
          await DownloadsExporter.export(files[i], path.basename(files[i].path));
      if (exported != null) {
        exportedPaths.add(exported);
      }
    }

    onProgress?.call('生成完成', 1);
    return PdfBatchResult(
      files: files,
      fileNames: fileNames,
      exportedPaths: exportedPaths,
    );
  }

  /// 将文件库中的 PDF 另存一份到公共下载目录 `Download/PDFMaker/`
  Future<File> downloadPdf(File pdfFile) async {
    try {
      final saved = await DownloadsExporter.export(
        pdfFile,
        path.basename(pdfFile.path),
      );
      if (saved == null) {
        throw Exception('无法保存到“下载”目录');
      }
      return pdfFile;
    } catch (e) {
      debugPrint('保存到下载目录出错: $e');
      rethrow;
    }
  }

  /// 调起系统分享面板分享一个或多个 PDF
  Future<void> sharePDFs(List<File> pdfFiles) async {
    try {
      await Share.shareXFiles(
        pdfFiles.map((f) => XFile(f.path)).toList(),
        subject: pdfFiles.length == 1 ? path.basename(pdfFiles.first.path) : null,
      );
    } catch (e) {
      debugPrint('分享 PDF 出错: $e');
      rethrow;
    }
  }

  /// 分享单个 PDF（保留原方法签名）
  Future<void> sharePDF(File pdfFile) => sharePDFs([pdfFile]);

  /// 保存图片到应用图片目录
  Future<File> saveImage(File imageFile) async {
    try {
      final imageDir = await getDefaultImageDirectory();
      final originalName = path.basenameWithoutExtension(imageFile.path);
      final extension = path.extension(imageFile.path);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '${originalName}_$timestamp$extension';
      final targetFile = File(path.join(imageDir, fileName));
      return await imageFile.copy(targetFile.path);
    } catch (e) {
      debugPrint('保存图片出错: $e');
      rethrow;
    }
  }

  /// 清理临时目录中超过 [maxAge] 的文件
  Future<void> cleanupOldTempFiles(
      {Duration maxAge = const Duration(days: 7)}) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final now = DateTime.now();
      await for (final entity
          in tempDir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          final stat = await entity.stat();
          if (now.difference(stat.modified) > maxAge) {
            try {
              await entity.delete();
            } catch (e) {
              debugPrint('删除临时文件失败: ${entity.path}');
            }
          }
        }
      }
    } catch (e) {
      debugPrint('清理临时文件出错: $e');
    }
  }
}


class _PrepareImageArgs {
  const _PrepareImageArgs({
    required this.path,
    required this.maxEdge,
    required this.enhanceMode,
  });

  final String path;
  final int maxEdge;
  final ScanEnhanceMode enhanceMode;
}

/// 后台 isolate 入口：解码 → 方向校正 → 降采样 → 增强扫描 → JPEG。
@pragma('vm:entry-point')
Uint8List? _prepareImageBytesTask(_PrepareImageArgs args) {
  final raw = File(args.path).readAsBytesSync();
  final decoded = img.decodeImage(raw);
  if (decoded == null) return null;

  var processed = img.bakeOrientation(decoded);
  final longest =
      processed.width > processed.height ? processed.width : processed.height;
  if (longest > args.maxEdge) {
    final scale = args.maxEdge / longest;
    processed = img.copyResize(
      processed,
      width: (processed.width * scale).round(),
      height: (processed.height * scale).round(),
      interpolation: img.Interpolation.linear,
    );
  }

  if (args.enhanceMode == ScanEnhanceMode.enhanced) {
    processed = ScanEnhancer.enhance(processed);
  }
  return img.encodeJpg(processed, quality: 88);
}
