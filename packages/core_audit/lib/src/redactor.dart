/// Audit-log redactor. Strips PII from any Map<String, Object?> before it is
/// persisted to the audit log. Never applied to the payload the user sees —
/// only to what is written to `audit_log.detail`.
class AuditRedactor {
  const AuditRedactor();

  static const _piiKeys = {
    'body', 'content', 'ocr_text', 'file_bytes', 'password', 'api_key',
    'access_token', 'refresh_token', 'phone', 'email', 'amount_paise',
    'raw_email_body', 'note',
  };

  Map<String, Object?> redact(Map<String, Object?> detail) {
    final out = <String, Object?>{};
    detail.forEach((k, v) {
      if (_piiKeys.contains(k)) {
        if (v == null) {
          out[k] = null;
        } else if (v is String) {
          out[k] = _mask(v);
        } else if (v is num) {
          out[k] = null;
        } else {
          out[k] = '<redacted>';
        }
      } else if (v is Map) {
        out[k] = redact(v.cast<String, Object?>());
      } else {
        out[k] = v;
      }
    });
    return out;
  }

  static String _mask(String s) {
    if (s.length <= 6) return '••••';
    return '${s.substring(0, 3)}••${s.substring(s.length - 3)}';
  }
}
