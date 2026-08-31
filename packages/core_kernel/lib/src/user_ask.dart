import 'package:meta/meta.dart';

/// A structured request from the assistant back to the user.
///
/// Emitted as part of [PendingUser]. The UI knows how to render each kind.
@immutable
sealed class UserAsk {
  const UserAsk({required this.prompt, this.context});

  final String prompt;
  final String? context;
}

@immutable
final class ChoiceAsk extends UserAsk {
  const ChoiceAsk({
    required super.prompt,
    required this.options,
    super.context,
  });

  final List<Choice> options;
}

@immutable
class Choice {
  const Choice({required this.id, required this.label, this.detail});
  final String id;
  final String label;
  final String? detail;
}

@immutable
final class ConfirmAsk extends UserAsk {
  const ConfirmAsk({
    required super.prompt,
    required this.payload,
    this.destructive = false,
    super.context,
  });

  final Map<String, Object?> payload;
  final bool destructive;
}

@immutable
final class TextAsk extends UserAsk {
  const TextAsk({
    required super.prompt,
    this.placeholder,
    this.multiline = false,
    super.context,
  });

  final String? placeholder;
  final bool multiline;
}

@immutable
final class ConsentAsk extends UserAsk {
  const ConsentAsk({
    required super.prompt,
    required this.purpose,
    required this.details,
    super.context,
  });

  final String purpose;
  final Map<String, String> details;
}
