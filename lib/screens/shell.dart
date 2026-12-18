import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'categories/categories_screen.dart';
import 'chat/chat_screen.dart';
import 'home/home_screen.dart';
import 'reminders/reminders_screen.dart';

/// Selected bottom-nav tab. Home's "Jebby se poocho" sets it to [botTab].
final tabProvider = NotifierProvider<TabIndex, int>(TabIndex.new);

class TabIndex extends Notifier<int> {
  @override
  int build() => 0;
  void select(int i) => state = i;
}

const botTab = 3;

/// A question another screen wants Jebby to answer. The chat sends it, so it
/// goes through the same consent check as typed messages, then clears it.
final askProvider = NotifierProvider<PendingQuestion, String?>(
  PendingQuestion.new,
);

class PendingQuestion extends Notifier<String?> {
  @override
  String? build() => null;
  void ask(String? question) => state = question;
}

/// 4-tab shell (AGENTS.md 12). IndexedStack keeps each tab's state.
class Shell extends ConsumerWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(tabProvider);
    return Scaffold(
      body: IndexedStack(
        index: tab,
        children: [
          const HomeScreen(),
          // Hidden slips must not fly into a form opened from another tab.
          HeroMode(enabled: tab == 1, child: const CategoriesScreen()),
          const RemindersScreen(),
          const ChatScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: ref.read(tabProvider.notifier).select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_rounded),
            selectedIcon: _Picked(Icons.home_rounded),
            label: 'Home',
            tooltip: 'Home tab',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_rounded),
            selectedIcon: _Picked(Icons.account_balance_wallet_rounded),
            label: 'Kharcha',
            tooltip: 'Kharcha tab: monthly costs',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_none_rounded),
            selectedIcon: _Picked(Icons.notifications_rounded, rings: true),
            label: 'Reminders',
            tooltip: 'Reminders tab: deadlines',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: _Picked(Icons.chat_bubble_rounded),
            label: 'Jebby',
            tooltip: 'Jebby tab: advisor chat',
          ),
        ],
      ),
    );
  }
}

/// The chosen tab's icon: pops into place, and the bell rings.
class _Picked extends StatelessWidget {
  const _Picked(this.icon, {this.rings = false});
  final IconData icon;
  final bool rings;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 600),
    builder: (_, t, child) => Transform.rotate(
      angle: rings ? math.sin(t * math.pi * 5) * (1 - t) * .5 : 0,
      alignment: Alignment.topCenter,
      child: Transform.scale(
        scale: .6 + .4 * Curves.easeOutBack.transform(t),
        child: child,
      ),
    ),
    child: Icon(icon),
  );
}
