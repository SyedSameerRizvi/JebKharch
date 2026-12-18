import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/bot/actions.dart';
import 'package:jebkharch/bot/snapshot.dart';
import 'package:jebkharch/models/category.dart';

Category _cat(int id, String name, int cost) =>
    Category(id: id, name: name, monthlyCost: cost, createdAt: DateTime(2026));

void main() {
  final cats = [
    _cat(1, 'Bykea', 1200),
    _cat(2, 'Netflix', 1100),
    _cat(3, 'Canteen', 3000),
    _cat(4, 'Mobile package', 600),
  ];

  void addsTo(String msg, String name, int amount) {
    final a = parseExpenseAction(msg, cats);
    expect(a, isA<AddToCategory>(), reason: msg);
    a as AddToCategory;
    expect((a.cat.name, a.amount), (name, amount), reason: msg);
  }

  group('add to a saved category', () {
    test('user example: bykea ma 500 mazeed add krde', () {
      addsTo('bykea ma 500 mazeed add krde', 'Bykea', 500);
      final a = parseExpenseAction('bykea ma 500 mazeed add krde', cats)
          as AddToCategory;
      expect(a.newCost, 1700);
      expect(a.summary, 'Bykea: Rs 1,200 → Rs 1,700');
      expect(a.proposal, contains('Rs 1,200 → Rs 1,700'));
    });

    test('shorthand amounts', () {
      addsTo('Netflix mein 1.5k add kar', 'Netflix', 1500);
      addsTo('2 hazar aur jor do canteen mein', 'Canteen', 2000);
      addsTo('BYKEA mein Rs 2,000 add karo', 'Bykea', 2000);
      addsTo('netflix plus 2k', 'Netflix', 2000);
      addsTo('mobile mein 300 aur daal do', 'Mobile package', 300);
      addsTo('mobile package mein 300 add', 'Mobile package', 300);
    });

    test('over the max cost is rejected', () {
      expect(parseExpenseAction('bykea mein 999999 add kar', cats), isNull);
    });
  });

  group('new category', () {
    test('user example: new kharcha add kro 2000 turf/football ka', () {
      final a = parseExpenseAction(
        'new kharcha add kro 2000 turf/football ka',
        cats,
      );
      expect(a, isA<NewCategory>());
      a as NewCategory;
      expect((a.name, a.amount), ('Turf/football', 2000));
      expect(a.summary, 'Naya: Turf/football Rs 2,000/month');
    });

    test('needs a new-word; unknown name alone is not enough', () {
      expect(parseExpenseAction('bykea mein 500 add', const []), isNull);
      final a = parseExpenseAction('naya kharcha gym 3000 add karo', const []);
      expect((a as NewCategory).name, 'Gym');
    });

    test('no name left is rejected', () {
      expect(parseExpenseAction('new kharcha add kro 2000', cats), isNull);
    });
  });

  group('does not trigger', () {
    for (final msg in [
      'Netflix 1200 ka hai kya rakhun?',
      'kya main 500 bacha sakta hun',
      'daily limit kitni hai',
      'bykea mein 500 aur netflix mein 300 add kar', // two amounts
      'bykea mein 1.5 add kar', // decimal without k
      'bykea mein 0 add kar',
      'agar bykea mein 500 add karun to?',
      'naya reminder add kro 5 baje assignment',
      'kal 11:59 assignment add kar',
      'bykea mein add kar',
    ]) {
      test(msg, () => expect(parseExpenseAction(msg, cats), isNull));
    }
  });

  test('doneLine wording for normal, over budget and no allowance', () {
    BotSnapshot snap(int allowance) => BotSnapshot(
      allowance: allowance,
      categories: [_cat(1, 'Bykea', 1700)],
      upcoming: const [],
      daysLeft: 10,
    );
    expect(
      doneLine('Bykea', 1700, snap(25000)),
      'Done ✅ Bykea ab Rs 1,700/month. Total Rs 1,700, ab Rs 2,330/day '
      'till month-end.',
    );
    expect(doneLine('Bykea', 1700, snap(1000)), contains('Rs 700 upar'));
    expect(doneLine('Bykea', 1700, snap(0)), endsWith('Total ab Rs 1,700.'));
  });
}
