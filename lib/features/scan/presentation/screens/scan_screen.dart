import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:paperwise_pdf_maker/core/commands/command_history.dart';
import 'package:paperwise_pdf_maker/core/commands/image_commands.dart';
import 'package:paperwise_pdf_maker/core/constants/app_constants.dart';
import 'package:paperwise_pdf_maker/core/utils/error_handler.dart';
import 'package:paperwise_pdf_maker/core/utils/permission_handler.dart';
import 'package:paperwise_pdf_maker/core/utils/scan_enhancer.dart';
import 'package:paperwise_pdf_maker/features/settings/domain/value_objects/compression_level.dart';
import 'package:paperwise_pdf_maker/features/settings/presentation/providers/settings_provider.dart';
import 'package:paperwise_pdf_maker/features/scan/domain/value_objects/page_size_mode.dart';
import 'package:paperwise_pdf_maker/features/scan/domain/value_objects/pdf_output_mode.dart';
import 'package:paperwise_pdf_maker/features/scan/presentation/screens/camera_scan_screen.dart';
import 'package:paperwise_pdf_maker/features/scan/presentation/screens/image_filter_editor_screen.dart';
import 'package:paperwise_pdf_maker/features/scan/presentation/screens/freeform_crop_screen.dart';
import 'package:paperwise_pdf_maker/features/library/data/services/pdf_service.dart';
import 'package:paperwise_pdf_maker/features/library/presentation/providers/library_provider.dart';
import 'package:paperwise_pdf_maker/features/scan/presentation/widgets/image_preview_card.dart';
import 'package:reorderable_grid_view/reorderable_grid_view.dart';

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  final List<File> _selectedImages = [];
  final PDFService _pdfService = PDFService();
  final CommandHistory _commandHistory = CommandHistory();
  bool _isProcessing = false;
  String _processingStatus = '';
  double? _processingProgress;
  PageSizeMode _pageSizeMode = PageSizeMode.a4;
  PdfOutputMode _outputMode = PdfOutputMode.single;
  ScanEnhanceMode _enhanceMode = ScanEnhanceMode.enhanced;
  String _scanName = AppConstants.defaultScanName;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider).settings;
    if (settings.enableTempCleanup) {
      unawaited(
        _pdfService.cleanupOldTempFiles(maxAge: settings.tempCleanupPeriod),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _scanName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo_outlined),
            tooltip: _commandHistory.undoDescription ?? '撤销',
            onPressed: _commandHistory.canUndo
                ? () {
                    setState(() {
                      _commandHistory.undo();
                    });
                  }
                : null,
          ),
          IconButton(
            icon: const Icon(Icons.redo_outlined),
            tooltip: _commandHistory.redoDescription ?? '重做',
            onPressed: _commandHistory.canRedo
                ? () {
                    setState(() {
                      _commandHistory.redo();
                    });
                  }
                : null,
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: '重命名',
            onPressed: _renameScan,
          ),
          IconButton(
            icon: const Icon(Icons.camera_alt_outlined),
            tooltip: '使用相机拍摄',
            onPressed: _openCameraScanner,
          ),
          IconButton(
            icon: const Icon(Icons.aspect_ratio_outlined),
            tooltip: '页面尺寸：${_pageSizeMode.displayName}',
            onPressed: _showPageSizeDialog,
          ),
        ],
      ),
      bottomNavigationBar: _ScanBottomControls(
        hasImages: _selectedImages.isNotEmpty,
        isProcessing: _isProcessing,
        outputMode: _outputMode,
        onOutputModeChanged: (mode) {
          if (_outputMode != mode) {
            setState(() => _outputMode = mode);
          }
        },
        enhanceMode: _enhanceMode,
        onEnhanceModeChanged: (mode) {
          if (_enhanceMode != mode) {
            setState(() => _enhanceMode = mode);
          }
        },
        onAddImages: _showAddImageModal,
        onGeneratePdf: _generatePDF,
      ),
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: _selectedImages.isEmpty
                      ? _ScanEmptyState(onAddImage: _showAddImageModal)
                      : _ImageGrid(
                          selectedImages: _selectedImages,
                          onReorder: (oldIndex, newIndex) {
                            setState(() {
                              _commandHistory.execute(
                                ReorderImagesCommand(
                                  images: _selectedImages,
                                  oldIndex: oldIndex,
                                  newIndex: newIndex,
                                ),
                              );
                            });
                            if (oldIndex != newIndex) {
                              unawaited(HapticFeedback.selectionClick());
                            }
                          },
                          onDelete: (index) {
                            setState(() {
                              _commandHistory.execute(
                                RemoveImageCommand(
                                  images: _selectedImages,
                                  image: _selectedImages[index],
                                ),
                              );
                            });
                            HapticFeedback.heavyImpact();
                          },
                          onCrop: (index) => _cropImage(index),
                          onEdit: (index) => _editImage(index),
                        ),
                ),
              ],
            ),
          ),
          if (_isProcessing)
            _ProcessingOverlay(
              status: _processingStatus,
              progress: _processingProgress,
            ),
        ],
      ),
    );
  }

  Future<File?> _compressImage(File file, int quality) async {
    try {
      final dir = await getTemporaryDirectory();
      final timestamp = DateTime.now().microsecondsSinceEpoch;
      final targetPath = path.join(
        dir.path,
        '${path.basenameWithoutExtension(file.path)}_$timestamp.jpg',
      );

      final result = await FlutterImageCompress.compressAndGetFile(
        file.path,
        targetPath,
        quality: quality,
        format: CompressFormat.jpeg,
      );

      return result != null ? File(result.path) : null;
    } catch (e) {
      debugPrint('压缩图片出错：$e');
      return null;
    }
  }

  Future<void> _cropImage(int index) async {
    final mode = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.crop_free),
              title: const Text('自由裁剪'),
              subtitle: const Text('手动调整文档四个角'),
              onTap: () => Navigator.pop(context, 'freeform'),
            ),
            ListTile(
              leading: const Icon(Icons.crop),
              title: const Text('系统裁剪'),
              subtitle: const Text('使用系统裁剪界面'),
              onTap: () => Navigator.pop(context, 'system'),
            ),
          ],
        ),
      ),
    );
    if (mode == null || !mounted) return;

    // Show loading state
    setState(() {
      _isProcessing = true;
      _processingStatus = '正在裁剪图片…';
    });

    File? result;
    try {
      if (mode == 'freeform') {
        result = await Navigator.of(context).push<File>(
          MaterialPageRoute(
            builder: (_) =>
                FreeformCropScreen(imageFile: _selectedImages[index]),
          ),
        );
      } else {
        final croppedFile = await ImageCropper().cropImage(
          sourcePath: _selectedImages[index].path,
          compressFormat: ImageCompressFormat.jpg,
          compressQuality: 100,
          uiSettings: [
            IOSUiSettings(
              title: '裁剪照片',
              embedInNavigationController: true,
            ),
          ],
        );
        if (croppedFile != null) result = File(croppedFile.path);
      }

      if (result != null && mounted) {
        setState(() {
          _processingStatus = '正在压缩图片…';
        });

        final compressionLevel =
            ref.read(settingsProvider).settings.compressionLevel;
        final compressedFile =
            await _compressImage(result, compressionLevel.quality);
        if (compressedFile != null && mounted) {
          setState(() {
            _commandHistory.execute(
              ReplaceImageCommand(
                images: _selectedImages,
                oldImage: _selectedImages[index],
                newImage: compressedFile,
              ),
            );
          });
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _editImage(int index) async {
    final filteredFile = await Navigator.of(context).push<File>(
      MaterialPageRoute(
        builder: (_) =>
            ImageFilterEditorScreen(imageFile: _selectedImages[index]),
      ),
    );

    if (filteredFile != null && mounted) {
      setState(() {
        _commandHistory.execute(
          ReplaceImageCommand(
            images: _selectedImages,
            oldImage: _selectedImages[index],
            newImage: filteredFile,
          ),
        );
      });
      HapticFeedback.lightImpact();
    }
  }

  Future<void> _openCameraScanner() async {
    final List<File>? newImages = await Navigator.push<List<File>?>(
      context,
      MaterialPageRoute(
        builder: (_) => const CameraScanScreen(),
      ),
    );
    if (newImages != null && newImages.isNotEmpty && mounted) {
      final compressionLevel =
          ref.read(settingsProvider).settings.compressionLevel;
      for (final file in newImages) {
        final compressed = await _compressImage(file, compressionLevel.quality);
        if (compressed != null) {
          setState(() {
            _commandHistory.execute(
              AddImageCommand(
                images: _selectedImages,
                image: compressed,
              ),
            );
          });
        }
      }
    }
  }

  Future<void> _showAddImageModal() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('拍照'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('从相册选择'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source != null && mounted) {
      // Check storage permission for gallery access
      if (source == ImageSource.gallery) {
        final hasPermission =
            await PermissionHandler.requestStoragePermission(context);
        if (!hasPermission) {
          return;
        }
      }

      final picker = ImagePicker();
      final compressionLevel =
          ref.read(settingsProvider).settings.compressionLevel;

      if (source == ImageSource.gallery) {
        final pickedFiles = await picker.pickMultiImage();
        if (pickedFiles.isNotEmpty && mounted) {
          for (final pickedFile in pickedFiles) {
            final compressedFile = await _compressImage(
                File(pickedFile.path), compressionLevel.quality);
            if (compressedFile != null) {
              setState(() {
                _commandHistory.execute(
                  AddImageCommand(
                    images: _selectedImages,
                    image: compressedFile,
                  ),
                );
              });
            }
          }
        }
      } else {
        final pickedFile = await picker.pickImage(source: source);
        if (pickedFile != null && mounted) {
          final compressedFile = await _compressImage(
              File(pickedFile.path), compressionLevel.quality);
          if (compressedFile != null) {
            setState(() {
              _commandHistory.execute(
                AddImageCommand(
                  images: _selectedImages,
                  image: compressedFile,
                ),
              );
            });
          }
        }
      }
    }
  }

  String _defaultTimestampName() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '扫描_${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }

  Future<void> _generatePDF() async {
    if (_selectedImages.isEmpty) return;

    String? pdfName;
    if (_scanName == AppConstants.defaultScanName) {
      pdfName = await _showPdfNameDialog();
      if (pdfName == null || pdfName.isEmpty || !mounted) return;
    } else {
      pdfName = _scanName;
    }
    final baseName = pdfName!
        .replaceFirst(RegExp(r'\.pdf$', caseSensitive: false), '')
        .trim();

    setState(() {
      _isProcessing = true;
      _processingStatus = '准备图片…';
      _processingProgress = 0;
      _commandHistory.clear();
    });

    try {
      final result = await _pdfService.createPdfsFromImages(
        List<File>.from(_selectedImages),
        baseName: baseName.isEmpty ? _defaultTimestampName() : baseName,
        outputMode: _outputMode,
        pageSizeMode: _pageSizeMode,
        enhanceMode: _enhanceMode,
        folderRelative: ref.read(libraryProvider).saveFolderRelative,
        onProgress: (status, progress) {
          if (!mounted) return;
          setState(() {
            _processingStatus = status;
            _processingProgress = progress;
          });
        },
      );

      // 刷新文件库，保证生成的 PDF 立刻出现在首页
      try {
        await ref.read(libraryProvider.notifier).loadPdfs();
      } catch (_) {}

      if (!mounted) return;
      final action = await _showResultDialog(result);
      if (!mounted) return;
      if (action == 'share') {
        await _pdfService.sharePDFs(result.files);
      } else if (action == 'open') {
        await OpenFilex.open(result.files.first.path);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ErrorHandler.showError(
        context,
        ErrorHandler.exceptionToFailure(e),
        onRetry: () => _generatePDF(),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<String?> _showResultDialog(PdfBatchResult result) async {
    final names = result.fileNames;
    final exported = result.exportedPaths;
    final isSingle = result.count == 1;
    final displayList = exported.isNotEmpty ? exported : names;
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.task_alt_rounded),
        title: Text(isSingle ? 'PDF 已生成' : '已生成 ${result.count} 个 PDF'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                exported.isNotEmpty
                    ? '已保存到“下载/PDFMaker”，可在文件管理器中查看：'
                    : '已保存到应用内文件库：',
              ),
              const SizedBox(height: 8),
              ...displayList.take(6).map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text('• $item', style: const TextStyle(fontSize: 12)),
                  )),
              if (displayList.length > 6)
                Text(
                  '…等共 ${displayList.length} 个文件',
                  style: const TextStyle(fontSize: 12),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'done'),
            child: const Text('完成'),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pop(dialogContext, 'share'),
            icon: const Icon(Icons.share_outlined),
            label: Text(isSingle ? '分享' : '分享全部'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, 'open'),
            icon: const Icon(Icons.open_in_new),
            label: const Text('打开'),
          ),
        ],
      ),
    );
  }

  Future<String?> _showPdfNameDialog() async {
    final controller = TextEditingController(text: _defaultTimestampName());
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('保存 PDF'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: '文件名',
            helperText: '同时保存到“下载/PDFMaker”与应用内文件库',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  Future<void> _renameScan() async {
    final controller = TextEditingController(text: _scanName);
    final newName = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('重命名'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: '输入文件名',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消')),
            TextButton(
                onPressed: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('保存')),
          ],
        );
      },
    );

    if (newName != null && newName.isNotEmpty && mounted) {
      setState(() => _scanName = newName);
    }
  }

  void _showPageSizeDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('选择页面尺寸'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<PageSizeMode>(
                title: Text(PageSizeMode.fit.displayName),
                value: PageSizeMode.fit,
                groupValue: _pageSizeMode,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _pageSizeMode = value);
                    Navigator.pop(context);
                  }
                },
              ),
              RadioListTile<PageSizeMode>(
                title: Text(PageSizeMode.a4.displayName),
                value: PageSizeMode.a4,
                groupValue: _pageSizeMode,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _pageSizeMode = value);
                    Navigator.pop(context);
                  }
                },
              ),
              RadioListTile<PageSizeMode>(
                title: Text(PageSizeMode.letter.displayName),
                value: PageSizeMode.letter,
                groupValue: _pageSizeMode,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _pageSizeMode = value);
                    Navigator.pop(context);
                  }
                },
              ),
              RadioListTile<PageSizeMode>(
                title: Text(PageSizeMode.legal.displayName),
                value: PageSizeMode.legal,
                groupValue: _pageSizeMode,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _pageSizeMode = value);
                    Navigator.pop(context);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
          ],
        );
      },
    );
  }
}

class _ScanBottomControls extends StatelessWidget {
  final bool hasImages;
  final bool isProcessing;
  final PdfOutputMode outputMode;
  final ValueChanged<PdfOutputMode> onOutputModeChanged;
  final ScanEnhanceMode enhanceMode;
  final ValueChanged<ScanEnhanceMode> onEnhanceModeChanged;
  final VoidCallback onAddImages;
  final VoidCallback onGeneratePdf;

  const _ScanBottomControls({
    required this.hasImages,
    required this.isProcessing,
    required this.outputMode,
    required this.onOutputModeChanged,
    required this.enhanceMode,
    required this.onEnhanceModeChanged,
    required this.onAddImages,
    required this.onGeneratePdf,
  });

  @override
  Widget build(BuildContext context) {
    if (!hasImages) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '输出方式',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<PdfOutputMode>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                  segments: PdfOutputMode.values
                      .map((mode) => ButtonSegment<PdfOutputMode>(
                            value: mode,
                            label: Text(mode.displayName, maxLines: 1),
                            tooltip: mode.description,
                          ))
                      .toList(),
                  selected: {outputMode},
                  onSelectionChanged: isProcessing
                      ? null
                      : (selection) {
                          if (selection.isNotEmpty) {
                            onOutputModeChanged(selection.first);
                          }
                        },
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '扫描效果',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SegmentedButton<ScanEnhanceMode>(
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                      ),
                      segments: ScanEnhanceMode.values
                          .map((mode) => ButtonSegment<ScanEnhanceMode>(
                                value: mode,
                                label: Text(mode.displayName, maxLines: 1),
                                tooltip: mode.description,
                              ))
                          .toList(),
                      selected: {enhanceMode},
                      onSelectionChanged: isProcessing
                          ? null
                          : (selection) {
                              if (selection.isNotEmpty) {
                                onEnhanceModeChanged(selection.first);
                              }
                            },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: isProcessing ? null : onAddImages,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: const Text('添加图片'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: isProcessing ? null : onGeneratePdf,
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: Text(
                        outputMode == PdfOutputMode.single ? '生成 PDF' : '生成多个 PDF',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProcessingOverlay extends StatelessWidget {
  final String status;
  final double? progress;

  const _ProcessingOverlay({required this.status, required this.progress});
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black54,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 240,
              child: LinearProgressIndicator(value: progress),
            ),
            const SizedBox(height: 20),
            Text(
              status,
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImageGrid extends StatelessWidget {
  final List<File> selectedImages;
  final void Function(int oldIndex, int newIndex) onReorder;
  final void Function(int index) onDelete;
  final void Function(int index) onCrop;
  final void Function(int index) onEdit;
  const _ImageGrid(
      {required this.selectedImages,
      required this.onReorder,
      required this.onDelete,
      required this.onCrop,
      required this.onEdit});
  @override
  Widget build(BuildContext context) {
    return ReorderableGridView.builder(
      itemCount: selectedImages.length,
      onReorder: onReorder,
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemBuilder: (context, index) {
        final imageFile = selectedImages[index];
        return ReorderableDragStartListener(
          key: ValueKey(imageFile.path),
          index: index,
          child: ImagePreviewCard(
            image: imageFile,
            index: index,
            onDelete: () => onDelete(index),
            onTap: () => onCrop(index),
            onCrop: () => onCrop(index),
            onEdit: () => onEdit(index),
          ),
        );
      },
    );
  }
}

class _ScanEmptyState extends StatelessWidget {
  final VoidCallback onAddImage;
  const _ScanEmptyState({required this.onAddImage});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.add_a_photo_outlined,
            size: 64,
            color: Colors.grey,
          ),
          const SizedBox(height: 16),
          const Text(
            '还没有选择图片',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '拍照或从相册选择图片来添加',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: onAddImage,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('添加图片'),
          ),
        ],
      ),
    );
  }
}
