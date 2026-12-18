import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'categories/categories_screen.dart';
import 'chat/chat_screen.dart';
import 'home/home_screen.dart';
import 'reminders/reminders_screen.dart';

/// Selected bottom-nav tab. Home's "Ask the bot" sets it to [botTab].
final tabProvider = NotifierProvider<TabIndex, int>(TabIndex.new);

class TabIndex extends Notifier<int> {
  @override
  int build() => 0;
  void select(int i) => state = i;
}

const botTab = 3;

/// 4-tab shell (AGENTS.md 12). IndexedStack keeps each tab's state.
class Shell extends ConsumerWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(tabProvider);
    return Scaffold(
      body: IndexedStack(
        index: tab,
        children: const [
          HomeScreen(),
          CategoriesScreen(),
          RemindersScreen(),
          ChatScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: ref.read(tabProvider.notifier).select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_rounded),
            label: 'Home',
            tooltip: 'Home tab',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_rounded),
            label: 'Kharcha',
            tooltip: 'Kharcha tab: monthly costs',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_none_rounded),
            label: 'Reminders',
            tooltip: 'Reminders tab: deadlines',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            label: 'Bot',
            tooltip: 'Bot tab: advisor chat',
          ),
        ],
      ),
    );
  }
}
