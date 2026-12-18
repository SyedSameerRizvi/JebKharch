import '../models/category.dart';
import 'snapshot.dart';

final _reminderAsk = RegExp(r'yaad|remind|alarm|notif');
final _deadlineAsk = RegExp(r'deadline|\bdue\b|assignment');

/// Shared category match for the offline answer and local comparison tiles.
Category? matchingCost(BotSnapshot s, String message) {
  final m = message.toLowerCase();
  return s.categories.where((c) {
    final word = c.name.trim().toLowerCase().split(' ').first;
    return word.isNotEmpty && m.contains(word);
  }).firstOrNull;
}

Category? comparisonCost(BotSnapshot s, String message) =>
    RegExp(
      r'\b(rakh\w*|chor\w*|chhor\w*|drop|keep|cut|cancel)\b',
      caseSensitive: false,
    ).hasMatch(message)
    ? switch (matchingCost(s, message)) {
        Category(once: true) => null, // already spent
        final c => c,
      }
    : null;

/// Offline / error / timeout reply (AGENTS.md 7.3). Scripted, local, and
/// built only from snapshot numbers, so airplane mode still gives real advice.
String fallbackReply(BotSnapshot s, String message) {
  final m = message.toLowerCase();

  // The bot never writes reminders (AGENTS.md 3.9).
  if (_reminderAsk.hasMatch(m)) {
    return 'Bhai main reminder set nahi kar sakta 🙏 Reminders tab mein add '
        'kar le, wahan se notification time pe aa jayegi.';
  }
  // The bot sees kharcha only, never reminders (AGENTS.md 3.9).
  if (_deadlineAsk.hasMatch(m)) {
    return 'Bhai main tere reminders nahi dekh sakta 🙏 Deadlines Reminders '
        'tab mein check kar le.';
  }
  if (s.allowance == 0 && s.categories.isEmpty) {
    return 'Pehle apna monthly jeb kharch aur fixed kharchay add kar, phir '
        'main proper hisaab bataunga 💸';
  }

  final parts = <String>[];
  final hit = matchingCost(s, message);

  final top = s.monthly.firstOrNull;
  if (hit != null && hit.once) {
    parts.add('${hit.name} pe ${formatRs(hit.monthlyCost)} lag chuke, wo to gaye.');
    if (s.allowance > 0) {
      parts.add(
        s.overBy > 0
            ? 'Ab allowance se ${formatRs(s.overBy)} upar hai, lock in fr.'
            : 'Ab month-end tak ${formatRs(s.dailyLimit)}/day max, lock in 🔒',
      );
    }
  } else if (hit != null) {
    final pct = s.pctOf(hit.monthlyCost);
    parts.add(
      '${hit.name} pe ${formatRs(hit.monthlyCost)}/month ja raha hai'
      '${pct != null ? ', $pct% of your jeb kharch' : ''}.',
    );
    if (s.allowance > 0) {
      parts.add(
        s.dailyIfDropped(hit) == 0
            ? 'Isay chor ke bhi budget cooked hai 💀 Ek aur kharcha bhi dekhna '
                  'paray ga, fr.'
            : 'Chor de to month-end tak ${formatRs(s.dailyIfDropped(hit))}/day milega, '
                  '${s.dailyLimit > 0 ? 'warna ${formatRs(s.dailyLimit)}/day' : 'abhi to roz ka kuch nahi bachta'}. '
                  'Soch le, fr 👀',
      );
    }
  } else if (s.categories.isEmpty) {
    parts.add(
      'Abhi koi fixed kharcha add nahi kiya. Poora ${formatRs(s.allowance)} free '
      'hai, yani ${formatRs(s.dailyLimit)}/day till month-end.',
    );
  } else {
    parts.add(
      'Is mahine ka kharcha ${formatRs(s.total)}, sab se bara ${s.categories.first.name} (${formatRs(s.categories.first.monthlyCost)}).',
    );
    if (s.allowance == 0) {
      parts.add(
        'Apna monthly allowance set kar de, phir daily limit bataunga.',
      );
    } else if (s.overBy > 0) {
      parts.add(
        'Bhai tu allowance se ${formatRs(s.overBy)} upar hai, budget cooked hai 💀 '
        '${top == null ? 'Ab month-end tak naya kuch nahi.' : '${top.name} se cutting shuru kar, sab se zyada asar wahin hai.'}'
        '${top != null && s.dailyIfDropped(top) > 0 ? ' Wo chora to ${formatRs(s.dailyIfDropped(top))}/day milega.' : ''} Lock in, fr.',
      );
    } else {
      parts.add(
        'Bacha ${formatRs(s.free)}, yani ${formatRs(s.dailyLimit)}/day max till month-end. '
        'Is mein reh liya to month lowkey set hai, no cap. Lock in 🔒',
      );
    }
  }
  return parts.join(' ');
}
