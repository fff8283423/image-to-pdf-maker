import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

class LibraryEmptyState extends StatelessWidget {
  const LibraryEmptyState({
    super.key,
    required this.searching,
    required this.query,
    required this.inFolder,
    required this.onScan,
    required this.onCreateFolder,
  });

  final bool searching;
  final String query;
  final bool inFolder;
  final VoidCallback onScan;
  final VoidCallback onCreateFolder;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            searching ? Icons.search_off : Icons.folder_open_outlined,
            size: 72,
            color: scheme.primary.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 16),
          Text(
            searching
                ? '没有匹配“$query”的文档'
                : inFolder
                    ? '此文件夹为空'
                    : '还没有文档',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            searching
                ? '请更换名称，或在首页搜索全部文档。'
                : '扫描文档或导入图片，开始使用吧。',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          if (!searching) ...[
            const SizedBox(height: 24),
            FilledButton(
              onPressed: onScan,
              child: const Text('扫描文档'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onCreateFolder,
              child: const Text('新建文件夹'),
            ),
          ],
        ],
      ).animate().fadeIn(duration: 300.ms),
    );
  }
}
