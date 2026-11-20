// Shared input rules. Pure Dart (no Flutter import) so they are easy to test.
// Every validator returns null when the value is fine, or a short message.

/// Removes control characters and trims. Use before saving free text.
String clean(String? s) =>
    (s ?? '').replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F]'), '').trim();

String? vRequired(String? v, [String what = 'This field']) =>
    clean(v).isEmpty ? '$what is required' : null;

String? vLength(String? v, {int min = 0, int max = 1000, String what = 'This field'}) {
  final s = clean(v);
  if (s.isEmpty && min > 0) return '$what is required';
  if (s.isNotEmpty && s.length < min) return '$what must be at least $min characters';
  if (s.length > max) return '$what must be at most $max characters';
  return null;
}

/// Person or business name: 2-80 chars, must contain a letter.
String? vName(String? v, {bool required = true, String what = 'Name'}) {
  final s = clean(v);
  if (s.isEmpty) return required ? '$what is required' : null;
  if (s.length < 2) return '$what is too short';
  if (s.length > 80) return '$what is too long (max 80)';
  if (!RegExp(r'\p{L}', unicode: true).hasMatch(s)) return '$what must contain letters';
  if (RegExp(r'[<>{}\[\]\\|^~`$]').hasMatch(s)) return '$what has characters that are not allowed';
  return null;
}

/// Digits left in a phone number after removing spaces, dashes and the plus.
String phoneDigits(String raw) => raw.replaceAll(RegExp(r'[^0-9]'), '');

/// 8-15 digits, only digits, spaces, dashes and one leading plus.
String? vPhone(String? v, {bool required = true}) {
  final s = clean(v);
  if (s.isEmpty) return required ? 'Phone number is required' : null;
  if (!RegExp(r'^\+?[0-9][0-9\s\-]*$').hasMatch(s)) return 'Enter a valid phone number';
  final d = phoneDigits(s).length;
  if (d < 8 || d > 15) return 'Enter a valid phone number';
  return null;
}

String? vWhatsapp(String? v) {
  final s = clean(v);
  if (s.isEmpty) return null; // optional
  final d = phoneDigits(s);
  if (!RegExp(r'^\+?[0-9\s\-]+$').hasMatch(s) || d.length < 9 || d.length > 15) {
    return 'Use digits with country code, e.g. 60123456789';
  }
  return null;
}

String? vEmailOptional(String? v) {
  final s = clean(v);
  if (s.isEmpty) return null;
  return _emailRe.hasMatch(s) && s.length <= 254 ? null : 'Enter a valid email';
}

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
bool isEmail(String? v) => _emailRe.hasMatch(clean(v)) && clean(v).length <= 254;

String? vUrlOptional(String? v) {
  final s = clean(v);
  if (s.isEmpty) return null;
  final u = Uri.tryParse(s.contains('://') ? s : 'https://$s');
  final ok = u != null && u.host.contains('.') && !s.contains(' ') &&
      (u.scheme == 'http' || u.scheme == 'https');
  return ok ? null : 'Enter a valid website, e.g. www.example.com';
}

/// Malaysian NRIC (12 digits, dashes allowed) or a passport (6-12 letters/digits).
String? vIdentityOptional(String? v) {
  final s = clean(v);
  if (s.isEmpty) return null;
  final compact = s.replaceAll('-', '').replaceAll(' ', '');
  if (RegExp(r'^\d{12}$').hasMatch(compact)) return null;
  if (RegExp(r'^[A-Za-z0-9]{6,12}$').hasMatch(compact) && RegExp(r'[A-Za-z]').hasMatch(compact)) {
    return null;
  }
  return 'Enter a 12-digit IC number or a passport number';
}

/// Company registration (SSM) or ID number: 5-30 letters, digits, dashes, slashes.
String? vRegNo(String? v, {bool required = true}) {
  final s = clean(v);
  if (s.isEmpty) return required ? 'This field is required' : null;
  if (!RegExp(r'^[A-Za-z0-9\-\/ ()]{5,30}$').hasMatch(s)) {
    return 'Enter 5-30 letters or digits';
  }
  return null;
}

String? vPrice(String? v, {double max = 100000}) {
  final n = double.tryParse(clean(v).replaceAll(',', ''));
  if (n == null || n <= 0) return 'Enter a number above 0';
  if (n > max) return 'That looks too high (max ${max.round()})';
  return null;
}

String? vSizeOptional(String? v) {
  final s = clean(v);
  if (s.isEmpty) return null;
  final n = double.tryParse(s);
  if (n == null || n <= 0) return 'Enter a number above 0';
  if (n > 10000) return 'That looks too large';
  return null;
}

String? vPostcodeMY(String? v) =>
    RegExp(r'^\d{5}$').hasMatch(clean(v)) ? null : '5-digit postcode';

// ---------------- passwords ----------------
bool hasLen(String s) => s.length >= 8;
bool hasCase(String s) => RegExp(r'[a-z]').hasMatch(s) && RegExp(r'[A-Z]').hasMatch(s);
bool hasNum(String s) => RegExp(r'\d').hasMatch(s);
bool hasSymbol(String s) => RegExp(r'[^A-Za-z0-9]').hasMatch(s);

String? vPasswordRules(String? v) {
  final s = v ?? '';
  if (!hasLen(s)) return 'At least 8 characters';
  if (s.length > 72) return 'At most 72 characters';
  if (!hasCase(s)) return 'Use upper and lowercase letters';
  if (!hasNum(s)) return 'Include a number';
  return null;
}

/// 0 (empty) .. 4 (strong).
int passwordScore(String s) {
  if (s.isEmpty) return 0;
  var n = 0;
  if (hasLen(s)) n++;
  if (hasCase(s)) n++;
  if (hasNum(s)) n++;
  if (hasSymbol(s) || s.length >= 12) n++;
  if (n == 4 && RegExp(r'^(?:password|12345678|qwerty)', caseSensitive: false).hasMatch(s)) {
    n = 2;
  }
  return n.clamp(1, 4);
}

// ---------------- phone numbers for SMS codes ----------------
/// Turns what a person types into E.164, e.g. "012-345 6789" -> "+60123456789".
/// [cc] is the default country code (Malaysia).
String toE164(String raw, {String cc = '60'}) {
  final s = clean(raw);
  final d = phoneDigits(s);
  if (d.isEmpty) return '';
  if (s.startsWith('+')) return '+$d';
  if (d.startsWith('00')) return '+${d.substring(2)}';
  if (d.startsWith('0')) return '+$cc${d.substring(1)}';
  if (d.startsWith(cc)) return '+$d';
  return '+$cc$d';
}

bool isE164(String s) => RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(s);

/// "+60123456789" -> "+60 12-••• 6789"
String maskPhone(String e164) {
  final d = phoneDigits(e164);
  if (d.length < 7) return e164;
  return '+${d.substring(0, 2)}•••••${d.substring(d.length - 4)}';
}

/// "alice@gmail.com" -> "a•••e@gmail.com"
String maskEmail(String email) {
  final at = email.indexOf('@');
  if (at < 2) return email;
  final name = email.substring(0, at);
  final shown = name.length <= 2 ? name[0] : '${name[0]}${'•' * 3}${name[name.length - 1]}';
  return '$shown${email.substring(at)}';
}
