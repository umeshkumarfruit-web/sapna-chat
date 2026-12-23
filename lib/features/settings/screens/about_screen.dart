import 'package:material_ui/material_ui.dart';

import '../../../config/app_config.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/components/settings_group.dart';
import '../../../shared/widgets/app_logo.dart';
import '../widgets/settings_page.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => SettingsPage(
    title: 'About ${AppConfig.appName}',
    children: [
      const SizedBox(height: 24),
      const Center(child: AppLogo(size: 112, showName: false)),
      const SizedBox(height: 14),
      Text(
        AppConfig.appName,
        textAlign: TextAlign.center,
        style: context.text.headlineMedium,
      ),
      Text(
        AppConfig.tagline,
        textAlign: TextAlign.center,
        style: context.text.bodyLarge?.copyWith(
          color: context.palette.textSecondary,
        ),
      ),
      const SizedBox(height: 8),
      SettingsGroup(
        children: [
          const SettingsTile(
            icon: Icons.new_releases_outlined,
            title: AppConfig.version,
            subtitle: 'Version, Phase 1 preview',
          ),
          SettingsTile(
            icon: Icons.article_outlined,
            title: 'Open-source licences',
            onTap: () => showLicensePage(
              context: context,
              applicationName: AppConfig.appName,
              applicationVersion: AppConfig.version,
              applicationIcon: const Padding(
                padding: EdgeInsets.all(12),
                child: AppLogo(size: 64, showName: false),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
