import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'categories/categories_screen.dart';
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
          BotPlaceholder(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: ref.read(tabProvider.notifier).select,
        destinations: const [
          NavigationDestination(icon: Text('🏠'), label: 'Home', tooltip: 'Home tab'),
          NavigationDestination(icon: Text('💸'), label: 'Kharcha', tooltip: 'Kharcha tab: monthly costs'),
          NavigationDestination(icon: Text('⏰'), label: 'Reminders', tooltip: 'Reminders tab: deadlines'),
          NavigationDestination(icon: Text('🤖'), label: 'Bot', tooltip: 'Bot tab: advisor chat'),
        ],
      ),
    );
  }
}

/// TODO(bot teammate): replace with the chat screen from lib/screens/chat/.
class BotPlaceholder extends StatelessWidget {
  const BotPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bot')),
    body: const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('Bot coming soon 🤖', textAlign: TextAlign.center),
      ),
    ),
  );
}
