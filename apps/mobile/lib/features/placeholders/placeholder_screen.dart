import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../shared/widgets/app_widgets.dart';

/// These tabs exist so the navigation shells are real and testable. Each is
/// replaced by its feature screen in the phase named in the roadmap.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: StateMessage(
        icon: Icons.construction_outlined,
        title: context.l10n.comingSoon,
        body: context.l10n.comingSoonBody,
      ),
    );
  }
}
