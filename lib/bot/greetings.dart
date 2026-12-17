import '../models/category.dart';
import 'snapshot.dart';

/// Home / chat greeting (AGENTS.md 7.3): scripted, local, instant.
String greeting(BotSnapshot s) {
  const hi = 'Assalam o alaikum bestie 👋';
  if (s.categories.isEmpty) {
    return '$hi Apne fixed kharchay Kharcha tab mein add kar, phir asli '
        'hisaab karte hain. Ya seedha kuch bhi pooch le.';
  }
  final pct = s.pctOf(s.total);
  if (pct == null) {
    return '$hi ${formatRs(s.total)} ja raha hai fixed kharchon mein. Allowance '
        'set kar de taake main daily limit bata sakun.';
  }
  final vibe = pct < 30
      ? 'Solid 😎'
      : pct < 60
      ? 'Not bad, not great 💀'
      : 'Bhai thora control 😭';
  final daily = s.overBy > 0
      ? 'Allowance se ${formatRs(s.overBy)} upar ho, cut karna paray ga.'
      : 'Month-end tak ${formatRs(s.dailyLimit)}/day max.';
  return '$hi ${formatRs(s.total)} already gaya fixed kharchon mein, $pct% of your '
      'jeb kharch. $vibe $daily';
}
