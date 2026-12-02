import 'package:iptvmac/ui/page_notice.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core_services.dart';
import 'dvr_service.dart';

/// In-app recording notifications only. No telemetry, OS permission or wake claim.
class DvrNoticeHost extends StatefulWidget {
  const DvrNoticeHost({super.key, required this.child});
  final Widget child;
  @override
  State<DvrNoticeHost> createState() => _DvrNoticeHostState();
}

class _DvrNoticeHostState extends State<DvrNoticeHost> {
  StreamSubscription<RecordingNotice>? subscription;
  @override
  void initState() {
    super.initState();
    subscription = context.read<CoreServices>().dvr.notices.listen((event) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showPageNotice(
            SnackBar(content: Text('${event.state}: ${event.title}')),
            important: event.state == 'failed',
          );
        }
      });
    });
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
