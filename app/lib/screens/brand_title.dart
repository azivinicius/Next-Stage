import 'package:material_ui/material_ui.dart';

import '../theme.dart';

// The top of each tab: the logo and the app's name above the title.
class BrandTitle extends StatelessWidget {
  const BrandTitle({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Image.asset(
              'assets/logo/logo.png',
              height: 30,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 8),
            const Text(
              'NEXT STAGE',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.3,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600),
        ),
        if (subtitle case final subtitle?)
          Text(
            subtitle,
            style: const TextStyle(fontSize: 16, color: AppColors.muted),
          ),
      ],
    );
  }
}
