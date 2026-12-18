import '../models/category.dart';
import 'snapshot.dart';

/// "Bykea mein 500 add kar" / "naya kharcha 2000 Turf": a change the user
/// asked for in chat. Parsed locally (no LLM) and only written after the user
/// taps Confirm, so the bot itself never changes data.
sealed class ExpenseAction {
  const ExpenseAction(this.amount);
  final int amount;

  /// Short card text, e.g. "Bykea: Rs 1,200 → Rs 1,700".
  String get summary;

  /// Chat line proposing the change.
  String get proposal;
}

class AddToCategory extends ExpenseAction {
  const AddToCategory(this.cat, super.amount);
  final Category cat;
  int get newCost => cat.monthlyCost + amount;

  @override
  String get summary =>
      '${cat.name}: ${formatRs(cat.monthlyCost)} → ${formatRs(newCost)}';

  @override
  String get proposal =>
      '${cat.name} ${formatRs(cat.monthlyCost)} → ${formatRs(newCost)} kar dun? '
      'Neeche confirm kar 👇';
}

class NewCategory extends ExpenseAction {
  const NewCategory(this.name, super.amount);
  final String name;

  @override
  String get summary => 'Naya: $name ${formatRs(amount)}/month';

  @override
  String get proposal =>
      "Naya kharcha '$name' ${formatRs(amount)}/month add kar dun? "
      'Confirm kar 👇';
}

/// The result line after a confirmed save, numbers from a fresh snapshot.
String doneLine(String name, int cost, BotSnapshot s, {bool once = false}) {
  final head =
      'Done ✅ $name ab ${formatRs(cost)}${once ? '' : '/month'}.';
  if (s.allowance <= 0) return '$head Total ab ${formatRs(s.total)}.';
  if (s.overBy > 0) {
    return '$head Total ${formatRs(s.total)}, allowance se '
        '${formatRs(s.overBy)} upar 😬';
  }
  return '$head Total ${formatRs(s.total)}, ab ${formatRs(s.dailyLimit)}/day '
      'till month-end.';
}

final _intent = RegExp(
  r'\b(add|daal|dal|daalo|dalo|jor|jod|jodo|joro|plus|mazeed|barha|barhao|barhado)\b',
);
final _newWord = RegExp(r'\b(new|naya|nayi|naye|kharcha|kharchay|expense|category)\b');
// Hypotheticals and reminder talk go to the bot, not to a write.
final _skip = RegExp(
  r'\b(agar|if|reminder|yaad|baje|deadline|assignment|due)\b',
);
// One amount: 500, 2,000, Rs 2000, 2k, 1.5k, 2 hazar.
final _amount = RegExp(
  r'(?<![\w.])(?:rs\.?\s*)?(\d+(?:,\d{2,3})*)(?:\.(\d+))?'
  r'(?:\s*(k(?![a-z])|hazar|hazaar|thousand))?(?![\d.,]*\d)',
);
const _filler = {
  'new', 'naya', 'nayi', 'naye', 'kharcha', 'kharchay', 'expense', 'category',
  'add', 'kro', 'karo', 'krdo', 'kardo', 'krde', 'karde', 'kar', 'do', 'de',
  'ka', 'ki', 'ke', 'ko', 'ma', 'mein', 'me', 'mai', 'main', 'mazeed', 'aur',
  'bhi', 'plus', 'daal', 'dal', 'daalo', 'dalo', 'jor', 'jod', 'jodo', 'joro',
  'please', 'pls', 'yaar', 'bhai', 'rs', 'rupay', 'rupaye', 'rupees', 'pkr',
  'month', 'monthly', 'mahina',
};

int? _parseAmount(RegExpMatch m) {
  final whole = m[1]!.replaceAll(',', '');
  final frac = m[2];
  final thousands = m[3] != null;
  if (whole.length > 7) return null;
  if (frac != null && (!thousands || frac.length > 3)) return null;
  var n = int.parse(whole) * (thousands ? 1000 : 1);
  if (frac != null) n += int.parse(frac.padRight(3, '0'));
  return n;
}

bool _hasWord(String text, String word) =>
    RegExp('(?<![\\w])${RegExp.escape(word)}(?![\\w])').hasMatch(text);

Category? _findCategory(String text, List<Category> categories) {
  final full = [
    for (final c in categories)
      if (c.name.trim().isNotEmpty && _hasWord(text, c.name.trim().toLowerCase()))
        c,
  ]..sort((a, b) => b.name.length.compareTo(a.name.length));
  if (full.isNotEmpty) return full.first;
  final first = [
    for (final c in categories)
      if (c.name.trim().split(RegExp(r'\s+')).first.toLowerCase() case final w
          when w.length >= 3 && _hasWord(text, w))
        c,
  ];
  return first.length == 1 ? first.single : null;
}

/// Null unless the message clearly asks to add one amount to a saved
/// category, or to add a new one. Questions with numbers stay with the bot.
ExpenseAction? parseExpenseAction(String message, List<Category> categories) {
  final text = message.toLowerCase();
  if (!_intent.hasMatch(text) || _skip.hasMatch(text)) return null;
  final amounts = _amount.allMatches(text).toList();
  if (amounts.length != 1) return null;
  final amount = _parseAmount(amounts.single);
  if (amount == null || amount <= 0) return null;

  final cat = _findCategory(text, categories);
  if (cat != null) {
    final action = AddToCategory(cat, amount);
    return validateCost('${action.newCost}') == null ? action : null;
  }
  if (!_newWord.hasMatch(text) || validateCost('$amount') != null) return null;

  final rest = text.replaceRange(amounts.single.start, amounts.single.end, ' ');
  final words = [
    for (final w in rest.split(RegExp(r'\s+')))
      if (w.replaceAll(RegExp(r'^[^\w/]+|[^\w/]+$'), '') case final t
          when t.isNotEmpty && !_filler.contains(t))
        t,
  ];
  final name = words.join(' ');
  if (validateCategoryName(name) != null) return null;
  return NewCategory(name[0].toUpperCase() + name.substring(1), amount);
}
