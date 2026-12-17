import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../models/category.dart';
import 'reminders_provider.dart' show databaseProvider;

/// All categories, oldest first. The bot snapshot uses
/// `monthlyTotal(list)` and each `name` + `monthlyCost`.
final categoriesProvider =
    AsyncNotifierProvider<CategoriesNotifier, List<Category>>(
      CategoriesNotifier.new,
    );

class CategoriesNotifier extends AsyncNotifier<List<Category>> {
  AppDatabase get _db => ref.read(databaseProvider);

  @override
  Future<List<Category>> build() => _db.categories();

  /// Insert when `id` is null, else update.
  Future<void> save(Category c) async {
    c.id == null ? await _db.insertCategory(c) : await _db.updateCategory(c);
    ref.invalidateSelf();
  }

  Future<void> delete(Category c) async {
    await _db.deleteCategory(c.id!);
    ref.invalidateSelf();
  }
}

/// Monthly allowance in PKR (0 = not set).
final allowanceProvider = AsyncNotifierProvider<AllowanceNotifier, int>(
  AllowanceNotifier.new,
);

class AllowanceNotifier extends AsyncNotifier<int> {
  AppDatabase get _db => ref.read(databaseProvider);

  @override
  Future<int> build() => _db.getAllowance();

  Future<void> set(int pkr) async {
    await _db.setAllowance(pkr);
    state = AsyncData(pkr);
  }
}

/// Whether onboarding finished. Invalidate after `setOnboarded()`.
final onboardedProvider = FutureProvider<bool>(
  (ref) => ref.read(databaseProvider).isOnboarded(),
);

/// Optional nickname for the Home greeting.
final nicknameProvider = FutureProvider<String?>(
  (ref) => ref.read(databaseProvider).getNickname(),
);
