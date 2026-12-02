import 'package:flutter/material.dart';

import 'identity.dart';

/// Approved, bundled identity; independent from user-editable appearance assets.
class BstvNavigationBrand extends StatelessWidget {
  const BstvNavigationBrand({super.key, this.demo = false});
  final bool demo;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Image.asset(
        'assets/icon/icon.png',
        key: const Key('bstv-navigation-logo'),
        width: 36,
        height: 36,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          '${BstvIdentity.name}${demo ? ' Demo Mode' : ''}',
          key: const Key('bstv-navigation-title'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}
