// Demo mode uses the same application shell, catalog and customization widgets.
// An inner navigator keeps every pushed route within the sandbox providers.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/bstv/core_services.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/bstv/shell.dart';
import 'package:iptvmac/app/device.dart';

import 'streaming_hub.dart';
import 'tv.dart';
import 'tv_density.dart';

import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/downloads/downloads_model.dart';
import 'package:iptvmac/l10n/app_localizations.dart';
import 'package:iptvmac/ui/theme.dart';

import 'demo_session.dart';

class DemoPreviewScreen extends StatefulWidget {
  const DemoPreviewScreen({super.key, this.previewTheme});
  final BstvThemePackage? previewTheme;
  @override
  State<DemoPreviewScreen> createState() => _DemoPreviewScreenState();
}

class _DemoPreviewScreenState extends State<DemoPreviewScreen> {
  late final DemoSession session;

  @override
  void initState() {
    super.initState();
    // The outer app already loaded the native package version at startup.
    // Copy only that metadata into the isolated Demo session.
    session = DemoSession(
      appVersion: context.read<LibraryModel?>()?.appVersion,
    );
  }

  late final Future<void> ready = prepare();
  Future<void> prepare() async {
    await session.initialize();
    if (widget.previewTheme != null) {
      await session.model.applyBstvTheme(widget.previewTheme!);
    }
  }

  @override
  void dispose() {
    session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: ready,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done ||
          snapshot.hasError) {
        return Scaffold(
          appBar: AppBar(title: Text('${BstvIdentity.name} Demo Mode')),
          body: Center(
            child: snapshot.hasError
                ? const Text(
                    'Demo library could not be opened. No real account data was changed.',
                  )
                : const CircularProgressIndicator(),
          ),
        );
      }
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<DemoSession>.value(value: session),
          ChangeNotifierProvider<LibraryModel>.value(value: session.model),
          ChangeNotifierProvider<DownloadsModel>.value(
            value: session.downloads,
          ),
          ChangeNotifierProvider<CoreServices>.value(value: session.core),
        ],
        child: Selector<LibraryModel, (String, DeviceLayoutProfile?)>(
          selector: (_, model) => (model.prefs.bstvTheme.encode(), model.prefs.layoutOverride),
          builder: (_, encoded, _) {
            final theme = BstvThemePackage.decode(encoded.$1);
            final accent = Color(theme.accentArgb);
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: '${BstvIdentity.name} Demo Mode',
              theme: tvTheme(
                theme.colors.apply(
                  theme.interface.apply(
                    Brand.theme(Brightness.light, accentOverride: accent),
                  ),
                ),
                theme.interface,
              ),
              darkTheme: tvTheme(
                theme.colors.apply(
                  theme.interface.apply(
                    Brand.theme(Brightness.dark, accentOverride: accent),
                  ),
                ),
                theme.interface,
              ),
              highContrastTheme: Brand.theme(
                Brightness.light,
                high: true,
                accentOverride: accent,
              ),
              highContrastDarkTheme: Brand.theme(
                Brightness.dark,
                high: true,
                accentOverride: accent,
              ),
              themeMode: switch (theme.appearance) {
                'light' => ThemeMode.light,
                'dark' => ThemeMode.dark,
                _ => ThemeMode.system,
              },
              locale: Localizations.localeOf(context),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  disableAnimations:
                      theme.interface.reducedMotion ||
                      MediaQuery.of(context).disableAnimations,
                ),
                child: isTelevision ? TvShell(child: child!) : child!,
              ),
              home: session.model.prefs.useStreamingLayout(MediaQuery.sizeOf(context).shortestSide)
                  ? StreamingHubShell(
                      demo: session,
                      onExitDemo: () => Navigator.of(this.context).pop(),
                    )
                  : BstvShell(
                      demo: session,
                      onExitDemo: () => Navigator.of(this.context).pop(),
                    ),
            );
          },
        ),
      );
    },
  );
}
