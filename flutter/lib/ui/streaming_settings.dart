import 'package:flutter/material.dart';
import 'package:iptvmac/ui/settings_screen.dart';

/// The streaming shell and classic shell now share the same settings workspace.
class StreamingSettings extends StatelessWidget {
  const StreamingSettings({super.key, this.initialCategory});
  final String? initialCategory;

  @override
  Widget build(BuildContext context) => SettingsScreen(initialCategory: initialCategory);
}
