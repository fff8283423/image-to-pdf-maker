import 'package:flutter/material.dart';
import 'package:paperwise_pdf_maker/core/constants/app_constants.dart';
import 'package:paperwise_pdf_maker/features/settings/presentation/screens/legal/privacy_policy_screen.dart';
import 'package:paperwise_pdf_maker/features/settings/presentation/screens/legal/terms_screen.dart';

/// 关于页面：应用信息、开源声明与法律条款（无任何外链）。
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('关于'),
      ),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(16.0),
              ),
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(Icons.document_scanner_outlined, size: 60),
                  const SizedBox(height: 8.0),
                  Text(
                    AppConstants.appName,
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4.0),
                  Text('版本 ${AppConstants.appVersion}', style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 12.0),
                  Text(
                    '选图或拍照，一键生成一个或多个 PDF。完全离线运行，不收集任何数据。',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              '开源声明',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              '本应用基于开源项目 PaperWise（MIT License，作者 Prateek）改造，并遵循其许可协议保留原始版权声明。',
              style: TextStyle(fontSize: 13),
            ),
          ),
          const Divider(indent: 16, endIndent: 16, height: 24),
          ListTile(
            leading: const Icon(Icons.gavel_outlined),
            title: const Text('用户协议'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TermsScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('隐私政策'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('开源许可'),
            onTap: () => showLicensePage(
              context: context,
              applicationName: AppConstants.appName,
              applicationVersion: AppConstants.appVersion,
            ),
          ),
          const SizedBox(height: 24.0),
        ],
      ),
    );
  }
}
