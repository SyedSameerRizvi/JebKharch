import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../theme.dart';
import 'reminders_provider.dart' show databaseProvider;

const _key = 'palette';

/// The look the user chose, for the very first frame. Never throws.
Future<Palette?> savedPalette(AppDatabase db) async {
  try {
    final id = await db.getSetting(_key);
    return palettes.where((p) => p.id == id).firstOrNull;
  } catch (_) {
    return null;
  }
}

/// The look of the app. A choice for this phone: not in the backup, and back to
/// the default after a log out.
final paletteProvider = NotifierProvider<PaletteNotifier, Palette>(
  PaletteNotifier.new,
);

class PaletteNotifier extends Notifier<Palette> {
  PaletteNotifier([this._saved]);
  Palette? _saved;

  @override
  Palette build() {
    final start = _saved ?? palettes.first;
    _saved = null; // built again after a log out: the default
    return start;
  }

  Future<void> choose(Palette p) async {
    state = p;
    try {
      await ref.read(databaseProvider).setSetting(_key, p.id);
    } catch (_) {
      // Only a look: it stays until the app closes.
    }
  }
}
