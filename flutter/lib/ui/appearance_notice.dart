import 'package:flutter/material.dart';
import 'page_notice.dart';

/// Appearance confirmations reserve space above the page and retain Undo.
void showAppearanceNotice(BuildContext context, String message, VoidCallback undo) {
  showPageBanner(ScaffoldMessenger.of(context), content: Text(message),
    duration: const Duration(seconds: 8), actionLabel: 'Undo',
    onAction: undo, icon: Icons.check_circle_outline);
}
