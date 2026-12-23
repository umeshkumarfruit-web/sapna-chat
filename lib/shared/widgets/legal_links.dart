import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_config.dart';

/// Links to the terms and the privacy policy on the website.
class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      for (final (label, page) in const [
        ('Terms of use', 'terms.html'),
        ('Privacy policy', 'privacy.html'),
      ])
        TextButton(
          onPressed: () => launchUrl(
            Uri.parse('${AppConfig.website}$page'),
            mode: LaunchMode.externalApplication,
          ),
          child: Text(label),
        ),
    ],
  );
}
