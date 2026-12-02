import 'package:iptvmac/bstv/core_services.dart';

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/factory_reset.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/app/recovery_backup.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/bstv/theme_package.dart';

class RecoverySection extends StatelessWidget {
  const RecoverySection({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Backup, Restore & Reset'),
      ),
      if (!isTelevision)
        ListTile(
          leading: const Icon(Icons.lock_outline),
          title: const Text('Create encrypted backup'),
          onTap: () => _backup(context, false),
        ),
      if (!isTelevision)
        ListTile(
          leading: const Icon(Icons.restore),
          title: const Text('Verify or restore encrypted backup'),
          onTap: () => _backup(context, true),
        ),
      ListTile(
        leading: const Icon(Icons.restart_alt),
        title: const Text('Recover default appearance'),
        subtitle: const Text(
          'Restore the default appearance without deleting IPTV accounts or library data.',
        ),
        onTap: () async {
          final model = context.read<LibraryModel>();
          final accepted = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Recover default appearance?'),
              content: const Text(
                'The active theme and device layout will be reset.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Recover'),
                ),
              ],
            ),
          );
          if (accepted == true) {
            await model.applyBstvTheme(BstvThemePackage.defaults());
            await model.applyDeviceLayout(null);
          }
        },
      ),
      if (FactoryReset.request != null)
        ListTile(
          key: const Key('factory-reset'),
          leading: Icon(
            Icons.warning_amber,
            color: Theme.of(context).colorScheme.error,
          ),
          title: const Text('Factory reset application'),
          subtitle: const Text(
            'Keep IPTV connections or erase local application data. Requires reopening the app.',
          ),
          onTap: () => _reset(context),
        ),
    ],
  );

  Future<void> _backup(BuildContext context, bool restoring) async {
    final model = context.read<LibraryModel>();
    try {
      Uint8List? bytes;
      if (restoring) {
        final file = await FilePicker.pickFile(type: FileType.any);
        if (file == null) return;
        if ((await file.length() ?? 0) > RecoveryBackup.maxBytes)
          throw const FormatException('Backup too large.');
        bytes = await file.readAsBytes();
      }
      if (!context.mounted) return;
      final options = await showDialog<_BackupOptions>(
        context: context,
        builder: (_) => _BackupDialog(restoring: restoring),
      );
      if (options == null) return;
      if (restoring) {
        final content = await RecoveryBackup.open(bytes!, options.password);
        if (!options.verifyOnly) {
          await RecoveryBackup.restore(
            model,
            content,
            appearance: options.appearance,
            accounts: options.accounts,
            favorites: options.favorites,
            history: options.history,
            collections: options.collections,
            passwords: options.passwords,
            assets: context.read<CoreServices?>()?.backgroundAssets,
          );
        }
      } else {
        final content = await RecoveryBackup.capture(
          model,
          appearance: options.appearance,
          accounts: options.accounts,
          favorites: options.favorites,
          history: options.history,
          collections: options.collections,
          passwords: options.passwords,
          assets: context.read<CoreServices?>()?.backgroundAssets,
        );
        final encrypted = await RecoveryBackup.seal(content, options.password);
        await RecoveryBackup.open(encrypted, options.password);
        final saved = await FilePicker.saveFile(
          fileName:
              'TV-backup-${DateTime.now().millisecondsSinceEpoch}.tvbackup',
          bytes: encrypted,
          type: FileType.custom,
          allowedExtensions: ['tvbackup'],
        );
        if (saved == null) return;
      }
      if (context.mounted)
        _message(
          context,
          options.verifyOnly
              ? 'Backup authentication verified.'
              : restoring
              ? 'Selected data restored.'
              : 'Encrypted backup exported.',
        );
    } catch (_) {
      if (context.mounted)
        _message(
          context,
          'Backup operation did not finish. Check the password, file and storage. A restore may have partially completed.',
        );
    }
  }

  Future<void> _reset(BuildContext context) async {
    final model = context.read<LibraryModel>();
    final keep = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const FactoryResetConfirmationDialog(),
    );
    if (keep == null || !context.mounted) return;
    try {
      if (model.syncing) throw StateError('Refresh in progress');
      await FactoryReset.request!(keep);
      if (context.mounted)
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (c) => PopScope(
            canPop: false,
            child: AlertDialog(
              title: const Text('Reset scheduled'),
              content: const Text(
                'Close the application completely and reopen it to finish the reset. Do not continue using this session.',
              ),
              actions: [
                FilledButton(
                  onPressed: () async {
                    await exitApp();
                  },
                  child: const Text('Close application'),
                ),
              ],
            ),
          ),
        );
    } catch (_) {
      if (context.mounted)
        _message(
          context,
          'Reset could not be scheduled. Finish active playback, recordings and downloads and try again.',
        );
    }
  }

  void _message(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

class FactoryResetConfirmationDialog extends StatefulWidget {
  const FactoryResetConfirmationDialog({super.key});
  @override
  State<FactoryResetConfirmationDialog> createState() => _FactoryResetConfirmationDialogState();
}

class _FactoryResetConfirmationDialogState extends State<FactoryResetConfirmationDialog> {
  bool keep = true;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Permanent factory reset'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'This cannot be undone. Local preferences, favorites, history and schedules will be erased. Only data included in a compatible backup can be restored. Existing backup files and completed media files are kept. Your cloud account is not deleted; you will be signed out locally.',
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: const Text('Keep IPTV accounts and credentials'),
            value: keep,
            onChanged: (v) => setState(() => keep = v),
          ),
          Text(
            keep
                ? 'IPTV connections will be retained.'
                : 'All saved IPTV connections will be removed.',
          ),
          const Text(
            'Choose Deny Reset to cancel and create an encrypted backup first if needed.',
          ),

        ],
      ),
    ),
    actions: [
      TextButton(
        autofocus: true,
        onPressed: () => Navigator.pop(context),
        child: const Text('Deny Reset'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, keep),
        child: const Text('Confirm Reset'),
      ),
    ],
  );
}

class _BackupOptions {
  const _BackupOptions(
    this.password,
    this.appearance,
    this.accounts,
    this.favorites,
    this.history,
    this.collections,
    this.passwords,
    this.verifyOnly,
  );
  final String password;
  final bool appearance,
      accounts,
      favorites,
      history,
      collections,
      passwords,
      verifyOnly;
}

class _BackupDialog extends StatefulWidget {
  const _BackupDialog({required this.restoring});
  final bool restoring;
  @override
  State<_BackupDialog> createState() => _BackupDialogState();
}

class _BackupDialogState extends State<_BackupDialog> {
  final password = TextEditingController();
  final repeat = TextEditingController();
  bool appearance = true,
      accounts = false,
      favorites = true,
      history = true,
      collections = true,
      passwords = false,
      verifyOnly = false;
  @override
  void dispose() {
    password.dispose();
    repeat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.restoring ? 'Restore or verify backup' : 'Create encrypted backup',
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.restoring)
            SwitchListTile(
              title: const Text('Verify only (no changes)'),
              value: verifyOnly,
              onChanged: (v) => setState(() => verifyOnly = v),
            ),
          if (!verifyOnly) ...[
            CheckboxListTile(
              title: const Text('Active appearance and layout'),
              value: appearance,
              onChanged: (v) => setState(() => appearance = v!),
            ),
            CheckboxListTile(
              title: const Text('IPTV connections (including playlist URLs)'),
              value: accounts,
              onChanged: (v) => setState(() => accounts = v!),
            ),
            CheckboxListTile(
              title: const Text('Favorites'),
              value: accounts && favorites,
              onChanged: accounts
                  ? (v) => setState(() => favorites = v!)
                  : null,
            ),
            CheckboxListTile(
              title: const Text('Watch history'),
              value: accounts && history,
              onChanged: accounts ? (v) => setState(() => history = v!) : null,
            ),
            CheckboxListTile(
              title: const Text('Collections and watchlist'),
              value: accounts && collections,
              onChanged: accounts
                  ? (v) => setState(() => collections = v!)
                  : null,
            ),
            CheckboxListTile(
              title: const Text('Xtream passwords'),
              value: accounts && passwords,
              onChanged: accounts
                  ? (v) => setState(() => passwords = v!)
                  : null,
            ),
          ],
          TextField(
            controller: password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Backup password'),
            onChanged: (_) => setState(() {}),
          ),
          if (!widget.restoring)
            TextField(
              controller: repeat,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm password'),
              onChanged: (_) => setState(() {}),
            ),
          if (!widget.restoring)
            const Text(
              'Use at least 12 characters. There is no password recovery.',
            ),
          if (widget.restoring && !verifyOnly)
            const Text(
              'Restoring merges selected library data and may replace the active appearance.',
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed:
            (verifyOnly || appearance || accounts) &&
                (widget.restoring
                    ? password.text.isNotEmpty
                    : password.text.length >= 12 &&
                          password.text == repeat.text)
            ? () => Navigator.pop(
                context,
                _BackupOptions(
                  password.text,
                  appearance,
                  accounts,
                  favorites,
                  history,
                  collections,
                  passwords,
                  verifyOnly,
                ),
              )
            : null,
        child: Text(
          verifyOnly
              ? 'Verify'
              : widget.restoring
              ? 'Restore'
              : 'Create',
        ),
      ),
    ],
  );
}
