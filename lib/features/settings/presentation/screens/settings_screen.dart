import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:paperwise_pdf_maker/features/library/data/services/library_paths.dart';
import 'package:paperwise_pdf_maker/core/utils/extensions.dart';
import 'package:paperwise_pdf_maker/features/settings/domain/value_objects/compression_level.dart';
import 'package:paperwise_pdf_maker/features/settings/domain/value_objects/theme_mode.dart';
import 'package:paperwise_pdf_maker/features/settings/presentation/providers/settings_provider.dart';
import 'package:paperwise_pdf_maker/features/settings/presentation/screens/about_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.embedded = false});

  final bool embedded;

  void _showThemeDialog(BuildContext context, WidgetRef ref) {
    final currentTheme = ref.read(settingsProvider).settings.themeMode;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('选择主题'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: ThemeMode.values.map((mode) {
              return RadioListTile<ThemeMode>(
                title: Text(mode.displayName),
                value: mode,
                groupValue: currentTheme,
                onChanged: (value) {
                  if (value != null) {
                    ref.read(settingsProvider.notifier).updateThemeMode(value);
                    Navigator.pop(context);
                  }
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  void _showCompressionDialog(BuildContext context, WidgetRef ref) {
    final currentLevel = ref.read(settingsProvider).settings.compressionLevel;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('图片压缩'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: CompressionLevel.values.map((level) {
                return RadioListTile<CompressionLevel>(
                  title: Text(level.displayName),
                  subtitle: Text(level.getDescription()),
                  value: level,
                  groupValue: currentLevel,
                  onChanged: (value) {
                    if (value != null) {
                      ref.read(settingsProvider.notifier).updateCompressionLevel(value);
                      Navigator.pop(context);
                    }
                  },
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsState = ref.watch(settingsProvider);
    final settings = settingsState.settings;

    if (settingsState.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !embedded,
        title: const Text('设置'),
      ),
      body: ListView(
        children: [
          _buildSectionHeader(context, '外观'),
          SwitchListTile(
            title: const Text('深色模式'),
            subtitle: Text(settings.themeMode.displayName),
            value: settings.themeMode == ThemeMode.dark,
            onChanged: (_) => _showThemeDialog(context, ref),
          ),
          SwitchListTile(
            title: const Text('纯黑背景（AMOLED）'),
            subtitle: const Text('深色模式下使用纯黑背景，更省电'),
            value: settings.useAmoledTheme,
            onChanged: (value) {
              ref.read(settingsProvider.notifier).updateAmoledTheme(value);
            },
          ),
          _buildSectionHeader(context, '图片质量'),
          ListTile(
            title: const Text('压缩级别'),
            subtitle: Text(settings.compressionLevel.getDescription()),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showCompressionDialog(context, ref),
          ),
          _buildSectionHeader(context, '存储'),
          FutureBuilder(
            future: LibraryPaths.pdfRoot(),
            builder: (context, snapshot) {
              final path = snapshot.data?.path ?? '加载中…';
              return ListTile(
                title: const Text('应用内文件库'),
                subtitle: Text(
                  'PDF 同时保存在应用私有目录与“下载/PDFMaker”中。\n当前文件库目录：$path',
                ),
                isThreeLine: true,
              );
            },
          ),
          SwitchListTile(
            title: const Text('自动清理临时文件'),
            subtitle: const Text('定期清理处理过程中产生的临时图片'),
            value: settings.enableTempCleanup,
            onChanged: (value) {
              ref.read(settingsProvider.notifier).updateTempCleanupSettings(
                    enabled: value,
                    period: settings.tempCleanupPeriod,
                  );
            },
          ),
          if (settings.enableTempCleanup)
            ListTile(
              title: const Text('清理周期'),
              subtitle: Text(settings.tempCleanupPeriod.toReadableString()),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showCleanupPeriodDialog(context, ref),
            ),
          _buildSectionHeader(context, '关于'),
          ListTile(
            title: const Text('关于'),
            trailing: const Icon(Icons.info_outline),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AboutScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 8.0),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  void _showCleanupPeriodDialog(BuildContext context, WidgetRef ref) {
    final currentPeriod = ref.read(settingsProvider).settings.tempCleanupPeriod;
    const periods = [
      Duration(days: 30),
      Duration(days: 90),
      Duration(days: 270),
      Duration(days: 365),
    ];

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('选择清理周期'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: periods.map((period) {
              return RadioListTile<Duration>(
                title: Text(period.toReadableString()),
                value: period,
                groupValue: currentPeriod,
                onChanged: (value) {
                  if (value != null) {
                    ref.read(settingsProvider.notifier).updateTempCleanupSettings(
                          enabled: true,
                          period: value,
                        );
                    Navigator.pop(context);
                  }
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }
}
