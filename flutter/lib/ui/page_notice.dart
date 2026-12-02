import 'dart:async';
import 'package:flutter/material.dart';

/// Page banners take part in Scaffold layout, unlike snackbars over bottom
/// controls. Keep actions and explicit warnings; start expiry only when shown.
void showPageBanner(ScaffoldMessengerState messenger, {
  required Widget content, Duration? duration = const Duration(seconds: 4),
  String? actionLabel, VoidCallback? onAction, IconData? icon,
}) {
  late ScaffoldFeatureController<MaterialBanner, MaterialBannerClosedReason> controller;
  var closed = false;
  void close() {
    if (closed || !messenger.mounted) return;
    closed = true;
    controller.close();
  }
  Widget action(String label, VoidCallback callback) => Builder(builder: (context) {
    final theme = Theme.of(context);
    return TextButton(
      style: TextButton.styleFrom(foregroundColor:
        theme.bannerTheme.contentTextStyle?.color ?? theme.colorScheme.onSurface),
      onPressed: callback, child: Text(label),
    );
  });
  controller = messenger.showMaterialBanner(MaterialBanner(
    content: _VisibleNotice(content: content, duration: duration, dismiss: close),
    leading: icon == null ? null : Icon(icon),
    forceActionsBelow: true,
    actions: [
      if (actionLabel != null && onAction != null)
        action(actionLabel, () { if (!closed) { close(); onAction(); } }),
      action('Dismiss', close),
    ],
  ));
  unawaited(controller.closed.then<void>((_) { closed = true; }));
}

extension PageNoticeMessenger on ScaffoldMessengerState {
  // Accept the existing message descriptors so no message, duration or action
  // is lost when moving existing call sites into the non-overlapping area.
  void showPageNotice(SnackBar notice, {bool important = false}) {
    showPageBanner(this, content: notice.content,
      duration: important || notice.persist == true || notice.action != null
          ? null : notice.duration,
      actionLabel: notice.action?.label, onAction: notice.action?.onPressed);
  }
}

class _VisibleNotice extends StatefulWidget {
  const _VisibleNotice({required this.content, required this.duration, required this.dismiss});
  final Widget content;
  final Duration? duration;
  final VoidCallback dismiss;
  @override
  State<_VisibleNotice> createState() => _VisibleNoticeState();
}
class _VisibleNoticeState extends State<_VisibleNotice> {
  Timer? timer;
  @override
  void initState() {
    super.initState();
    final duration = widget.duration;
    if (duration != null) timer = Timer(duration, widget.dismiss);
  }
  @override
  void dispose() { timer?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Semantics(liveRegion: true,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .22),
      child: SingleChildScrollView(child: widget.content),
    ),
  );
}
