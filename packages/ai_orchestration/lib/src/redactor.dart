/// Redacts sensitive tokens before cloud LLM handoff.
///
/// Never opinionated about what redaction means for the app UI — only about
/// the payload that will leave the device.
class Redactor {
  final _phone = RegExp(r'\+?\d[\d\s\-]{6,}\d');
  final _accountLike = RegExp(r'\b\d{9,18}\b');
  final _last4 = RegExp(r'\b(?:X{2,}|\*{2,})\d{4}\b');
  final _email = RegExp(r'[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[A-Za-z]{2,}');

  RedactionResult redact(String input) {
    final tokens = <String, String>{};
    var phoneIdx = 0;
    var accountIdx = 0;
    var emailIdx = 0;

    String replaceAll(String s, RegExp p, String prefix, int Function() nextIdx) {
      return s.replaceAllMapped(p, (m) {
        final token = '<$prefix#${nextIdx()}>';
        tokens[token] = m.group(0)!;
        return token;
      });
    }

    var s = input;
    s = replaceAll(s, _phone, 'phone', () => ++phoneIdx);
    s = replaceAll(s, _email, 'email', () => ++emailIdx);
    s = replaceAll(s, _accountLike, 'acct', () => ++accountIdx);
    s = s.replaceAllMapped(_last4, (m) => '<acct-last4>');
    return RedactionResult(text: s, tokens: tokens);
  }
}

class RedactionResult {
  const RedactionResult({required this.text, required this.tokens});
  final String text;
  final Map<String, String> tokens; // token -> original
}
