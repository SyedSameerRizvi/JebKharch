/// Local timeline entry. Only role and content belong in the network payload.
/// [local] marks turns handled on the phone (add-expense commands, proposals,
/// Confirm/Cancel results): they are never sent to the bot.
typedef ChatEntry = ({
  String role,
  String content,
  DateTime createdAt,
  bool local,
});
