// Reuse the working guide and player. Never start a stream on focus alone.
import 'package:flutter/material.dart';
import 'demo_session.dart';
import 'demo_pages.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/bstv/guide_screen.dart';
import 'package:iptvmac/bstv/dvr_screen.dart';
import 'package:iptvmac/ui/browse_screen.dart';
import 'package:iptvmac/core/models.dart';

class StreamingLivePage extends StatelessWidget {
  const StreamingLivePage({super.key, required this.page,this.demo});
  final String page;
  final DemoSession? demo;
  @override
  Widget build(BuildContext context) {
    if (BstvIdentity.name == 'GET ETV') return const SizedBox.shrink();
    if(demo!=null)return page=='DVR'?DemoDvrPage(session:demo!):DemoGuidePage(session:demo!);
    return switch (page) {
      'Guide' => const GuideScreen(),
      'DVR' => const DvrScreen(),
      _ => const BrowseScreen(type: ItemType.live),
    };
  }
}
