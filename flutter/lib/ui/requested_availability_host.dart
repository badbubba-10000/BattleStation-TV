import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/core/entertainment_evolution.dart';

import 'page_notice.dart';

/// Local catalog changes only. This never polls or contacts an external service.
class RequestedAvailabilityHost extends StatefulWidget {
  const RequestedAvailabilityHost({super.key, required this.child});
  final Widget child;
  @override
  State<RequestedAvailabilityHost> createState() =>
      _RequestedAvailabilityHostState();
}

class _RequestedAvailabilityHostState extends State<RequestedAvailabilityHost> {
  bool pending = false;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>(),
        store = EntertainmentStore(model.db.raw);
    if (!pending && store.settings['notifications'] == true) {
      final matches = store
          .availableRequests(model.allOrganizedLibrary)
          .where((key) => store.get('request', key)['notified'] != true)
          .toList();
      if (matches.isNotEmpty) {
        pending = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final messenger = ScaffoldMessenger.maybeOf(context);
          if (messenger != null) {
            model.editLibrary((db) {
              final state = EntertainmentStore(db);
              for (final key in matches) {
                state.put(
                  'request',
                  key,
                  state.get('request', key)..['notified'] = true,
                );
              }
            });
            messenger.showPageNotice(
              SnackBar(
                content: Text(
                  '${matches.length} requested title(s) are now available in your local library. Open Library → Entertainment Studio → Requests.',
                ),
              ),
            );
          }
          pending = false;
        });
      }
    }
    return widget.child;
  }
}
