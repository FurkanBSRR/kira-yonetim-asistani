import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Mock (demo) modda tüm ekranların sol alt köşesinde görünen küçük
/// "Demo modu" şeridi. Yalnızca çizilir, dokunmaları engellemez.
class DemoModeBanner extends StatelessWidget {
  const DemoModeBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Banner(
      key: const Key('demo_mode_banner'),
      message: 'Demo modu',
      location: BannerLocation.bottomStart,
      color: AppColors.warning,
      textStyle: const TextStyle(
        color: Color(0xFF1F2937),
        fontSize: 10,
        fontWeight: FontWeight.w700,
        height: 1,
      ),
      child: child,
    );
  }
}
