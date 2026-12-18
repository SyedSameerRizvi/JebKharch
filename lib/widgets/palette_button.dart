import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/palette_provider.dart';
import '../theme.dart';
import 'motion.dart';
import 'pocket.dart';

/// Opens the sheet where the user picks the app's colours.
class PaletteButton extends StatelessWidget {
  const PaletteButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Colours',
    icon: const Icon(Icons.palette_outlined),
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _PaletteSheet(),
    ),
  );
}

class _PaletteSheet extends ConsumerWidget {
  const _PaletteSheet();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(paletteProvider);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Apna vibe chuno',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < palettes.length; i += 2)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    for (final p in palettes.skip(i).take(2)) ...[
                      if (p != palettes[i]) const SizedBox(width: 12),
                      Expanded(
                        child: _Look(
                          palette: p,
                          chosen: p.id == chosen.id,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ref.read(paletteProvider.notifier).choose(p);
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One look, shown in its own colours.
class _Look extends StatelessWidget {
  const _Look({
    required this.palette,
    required this.chosen,
    required this.onTap,
  });
  final Palette palette;
  final bool chosen;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: chosen,
    label: palette.name,
    excludeSemantics: true,
    onTap: onTap,
    child: Pressable(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 250),
          padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
          decoration: BoxDecoration(
            color: palette.ground,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: chosen ? context.colors.pocket : context.colors.line,
              width: chosen ? 4 : 1,
            ),
          ),
          child: Theme(
            data: themeFor(palette),
            child: Column(
              children: [
                SizedBox(
                  width: 92,
                  // The chosen one is awake.
                  child: Pocket(alive: chosen, shy: !chosen),
                ),
                const SizedBox(height: 12),
                Text(
                  palette.name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
