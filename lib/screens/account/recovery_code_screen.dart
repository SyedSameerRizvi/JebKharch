import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/account_provider.dart';

/// Shows a new recovery code once. We cannot show it again: only a key locked
/// with it is stored.
class RecoveryCodeScreen extends ConsumerStatefulWidget {
  const RecoveryCodeScreen({super.key, required this.code});
  final String code;

  @override
  ConsumerState<RecoveryCodeScreen> createState() => _RecoveryCodeState();
}

class _RecoveryCodeState extends ConsumerState<RecoveryCodeScreen> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Recovery code')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Save this code 🔑', style: text.headlineSmall),
            const SizedBox(height: 8),
            const Text(
              'If you forget your password, this code is the only way to open '
              'your backup. We can\'t see it, and we can\'t show it again.',
            ),
            const SizedBox(height: 24),
            SelectableText(
              widget.code,
              textAlign: TextAlign.center,
              style: text.headlineSmall?.copyWith(
                fontFamily: 'monospace',
                fontSize: 24,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: widget.code));
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Copied. Ab kahin save kar lo.'),
                  ),
                );
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copy'),
            ),
            const SizedBox(height: 16),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('I saved it somewhere safe, not only here'),
              value: _saved,
              onChanged: (v) => setState(() => _saved = v ?? false),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saved
                  ? () => ref.read(newRecoveryCodeProvider.notifier).set(null)
                  : null,
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
  }
}
