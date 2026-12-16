import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:paperwise_pdf_maker/core/theme/app_tokens.dart';
import 'package:paperwise_pdf_maker/features/library/domain/entities/pdf_entity.dart';
import 'package:paperwise_pdf_maker/features/library/presentation/providers/library_provider.dart';
import 'package:paperwise_pdf_maker/features/library/presentation/screens/pdf_merge_screen.dart';
import 'package:paperwise_pdf_maker/features/library/presentation/screens/pdf_split_screen.dart';
import 'package:paperwise_pdf_maker/features/scan/presentation/screens/scan_screen.dart';
import 'package:paperwise_pdf_maker/features/settings/domain/value_objects/compression_level.dart';
import 'package:paperwise_pdf_maker/features/settings/presentation/providers/settings_provider.dart';

class ToolsScreen extends ConsumerWidget {
  const ToolsScreen({super.key});

  Future<PdfEntity?> _pickPdf(BuildContext context, WidgetRef ref) async {
    final pdfs = ref.read(libraryProvider).pdfs;
    if (pdfs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先扫描或导入一个 PDF')),
      );
      return null;
    }
    return showModalBottomSheet<PdfEntity>(
      context: context,
      builder: (context) => ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
            child: Text(
              '选择 PDF',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          for (final pdf in pdfs)
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: Text(pdf.name),
              onTap: () => Navigator.pop(context, pdf),
            ),
        ],
      ),
    );
  }

  Future<List<PdfEntity>?> _pickPdfs(BuildContext context, WidgetRef ref) async {
    final pdfs = ref.read(libraryProvider).pdfs;
    if (pdfs.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('至少需要两个 PDF 才能合并')),
      );
      return null;
    }
    final selected = <PdfEntity>{};
    return showDialog<List<PdfEntity>>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('选择要合并的 PDF'),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final pdf in pdfs)
                      CheckboxListTile(
                        value: selected.contains(pdf),
                        title: Text(pdf.name),
                        onChanged: (value) {
                          setState(() {
                            if (value == true) {
                              selected.add(pdf);
                            } else {
                              selected.remove(pdf);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: selected.length >= 2
                      ? () => Navigator.pop(context, selected.toList())
                      : null,
                  child: const Text('继续'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compression =
        ref.watch(settingsProvider).settings.compressionLevel.displayName;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('工具'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.space16),
        children: [
          Text(
            'PDF 工具',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          _ToolTile(
            icon: Icons.document_scanner_outlined,
            title: '扫描或导入',
            subtitle: '拍照、相册、裁剪、滤镜与页面尺寸',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ScanScreen()),
              );
            },
          ),
          _ToolTile(
            icon: Icons.merge_type,
            title: '合并 PDF',
            subtitle: '合并两个或更多文档',
            onTap: () async {
              final pdfs = await _pickPdfs(context, ref);
              if (pdfs == null || !context.mounted) return;
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PdfMergeScreen(pdfs: pdfs)),
              );
            },
          ),
          _ToolTile(
            icon: Icons.call_split,
            title: '拆分 PDF',
            subtitle: '提取页面或逐页保存',
            onTap: () async {
              final pdf = await _pickPdf(context, ref);
              if (pdf == null || !context.mounted) return;
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PdfSplitScreen(pdf: pdf)),
              );
            },
          ),
          const SizedBox(height: 24),
          Text(
            '质量',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          _ToolTile(
            icon: Icons.compress,
            title: '扫描压缩',
            subtitle: '当前图片质量：$compression',
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    '可在“设置 → 图片质量”中调整压缩级别，生成 PDF 时生效。',
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: scheme.surfaceContainerLowest,
        borderRadius: AppTokens.borderRadiusMd,
        child: ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
            child: Icon(icon),
          ),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
        ),
      ),
    );
  }
}