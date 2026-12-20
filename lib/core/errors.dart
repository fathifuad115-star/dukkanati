import 'dart:async';
import 'dart:io';

/// True when the failure means "no usable connection" (keep the operation queued).
bool isNetworkError(Object e) {
  if (e is SocketException || e is TimeoutException) return true;
  final s = e.toString();
  return s.contains('SocketException') ||
      s.contains('ClientException') ||
      s.contains('Failed host lookup') ||
      s.contains('Connection closed') ||
      s.contains('HandshakeException') ||
      s.contains('Connection refused') ||
      s.contains('Network is unreachable');
}

/// True when the session is missing/expired (keep queued; user must sign in again).
bool isAuthError(Object e) {
  final s = e.toString();
  return s.contains('JWT expired') ||
      s.contains('PGRST301') ||
      s.contains('PGRST303') ||
      s.contains('Authentication required') ||
      s.contains('AuthSessionMissing');
}

/// Arabic, user-facing description of a failure.
String describeError(Object e) {
  final s = e.toString();
  final stock = RegExp(r'Insufficient stock for ([^,)]+)').firstMatch(s);
  if (stock != null) return 'المخزون غير كافٍ للمنتج: ${stock.group(1)}';
  if (s.contains('Customer not found')) return 'الزبون غير موجود أو مؤرشف.';
  if (s.contains('Product not found')) return 'المنتج غير موجود أو مؤرشف.';
  if (s.contains('entry is immutable'))
    return 'الحركة المالية لا يمكن تعديلها، يمكن إلغاؤها فقط.';
  if (s.contains('transfer is immutable'))
    return 'الحوالة لا يمكن تعديلها، يمكن إلغاؤها فقط.';
  if (s.contains('Invalid item quantity')) return 'كمية غير صالحة.';
  if (s.contains('Debt amount must be positive') ||
      s.contains('Sale total must be positive')) {
    return 'يجب أن يكون المبلغ أكبر من صفر.';
  }
  if (s.contains('Row not found or not permitted'))
    return 'السجل غير موجود أو ليست لديك صلاحية عليه.';
  if (s.contains('row-level security') || s.contains('42501')) {
    return 'ليست لديك صلاحية لهذه العملية.';
  }
  if (isAuthError(e)) return 'انتهت الجلسة. سجّل الدخول من جديد.';
  if (isNetworkError(e)) return 'تعذّر الاتصال بالإنترنت.';
  return 'تعذّر إتمام العملية. (${s.length > 140 ? s.substring(0, 140) : s})';
}
