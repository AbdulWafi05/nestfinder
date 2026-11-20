import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_service.dart' show AuthException;
import 'profile_service.dart' show Property;

class AdminStats {
  final int pendingApplications, pendingListings, liveListings, users, banned;
  const AdminStats({
    this.pendingApplications = 0,
    this.pendingListings = 0,
    this.liveListings = 0,
    this.users = 0,
    this.banned = 0,
  });

  factory AdminStats.fromMap(Map<String, dynamic> m) {
    int n(String k) => (m[k] as num?)?.toInt() ?? 0;
    return AdminStats(
      pendingApplications: n('pending_applications'),
      pendingListings: n('pending_listings'),
      liveListings: n('live_listings'),
      users: n('users'),
      banned: n('banned'),
    );
  }
}

/// A "become a landlord" request.
class LandlordApplication {
  final String id, businessName, businessType, registrationNo, contactName;
  final String phone, email, address, description, status, adminNote;
  final List<String> documents;
  final DateTime? createdAt;

  LandlordApplication.fromMap(Map<String, dynamic> m)
    : id = m['id'].toString(),
      businessName = (m['business_name'] ?? '').toString(),
      businessType = (m['business_type'] ?? '').toString(),
      registrationNo = (m['registration_no'] ?? '').toString(),
      contactName = (m['contact_name'] ?? '').toString(),
      phone = (m['phone'] ?? '').toString(),
      email = (m['email'] ?? '').toString(),
      address = (m['address'] ?? '').toString(),
      description = (m['description'] ?? '').toString(),
      status = (m['status'] ?? 'pending').toString(),
      adminNote = (m['admin_note'] ?? '').toString(),
      documents = m['document_paths'] is List
          ? (m['document_paths'] as List).map((e) => e.toString()).toList()
          : <String>[],
      createdAt = DateTime.tryParse((m['created_at'] ?? '').toString());
}

class AdminListing {
  final Property property;
  final bool approved;
  final String? rejectionReason;
  const AdminListing(this.property, this.approved, this.rejectionReason);
}

class AdminUser {
  final String id, username, email, role, banReason;
  final bool banned;
  final DateTime? createdAt, deactivatedAt, lastSignIn;

  /// 'user' | 'admin' | '' (who deactivated the account)
  final String deactivatedBy;

  bool get deactivated => deactivatedAt != null;

  /// Not signed in for [days] days (or never since creating the account).
  bool inactiveFor(int days) {
    final last = lastSignIn ?? createdAt;
    return last != null && DateTime.now().difference(last).inDays >= days;
  }

  AdminUser.fromMap(Map<String, dynamic> m)
    : id = m['id'].toString(),
      username = (m['username'] ?? '').toString(),
      email = (m['email'] ?? '').toString(),
      role = (m['role'] ?? 'customer').toString(),
      banned = (m['is_banned'] as bool?) ?? false,
      banReason = (m['ban_reason'] ?? '').toString(),
      createdAt = DateTime.tryParse((m['created_at'] ?? '').toString()),
      deactivatedAt = DateTime.tryParse((m['deactivated_at'] ?? '').toString()),
      deactivatedBy = (m['deactivated_by'] ?? '').toString(),
      lastSignIn = DateTime.tryParse((m['last_sign_in_at'] ?? '').toString());
}

/// An unban / reactivation request sent by a user.
class AccountReport {
  final String id, email, kind, reasonType, message, status, adminNote;
  final DateTime? createdAt;
  AccountReport.fromMap(Map<String, dynamic> m)
    : id = m['id'].toString(),
      email = (m['email'] ?? '').toString(),
      kind = (m['kind'] ?? '').toString(),
      reasonType = (m['reason_type'] ?? '').toString(),
      message = (m['message'] ?? '').toString(),
      status = (m['status'] ?? 'pending').toString(),
      adminNote = (m['admin_note'] ?? '').toString(),
      createdAt = DateTime.tryParse((m['created_at'] ?? '').toString());
}

/// Everything the admin console needs. The database re-checks is_admin() on
/// every call (see supabase/admin_setup.sql), so a normal user cannot use any of it.
class AdminService {
  AdminService._();
  static sb.SupabaseClient get _db => sb.Supabase.instance.client;

  static Future<T> _run<T>(Future<T> Function() job) async {
    try {
      return await job().timeout(const Duration(seconds: 30));
    } on sb.PostgrestException catch (e) {
      throw AuthException(e.message);
    } on sb.StorageException catch (e) {
      throw AuthException(e.message);
    } on TimeoutException {
      throw const AuthException('The server took too long. Check your connection.');
    }
  }

  // ----- dashboard -----
  static Future<AdminStats> stats() => _run(() async {
    final r = await _db.rpc('admin_stats');
    return AdminStats.fromMap(Map<String, dynamic>.from(r as Map));
  });

  // ----- landlord requests -----
  /// [status] = pending | approved | rejected
  static Future<List<LandlordApplication>> applications(String status) => _run(() async {
    final rows = await _db
        .from('landlord_applications')
        .select()
        .eq('status', status)
        .order('created_at', ascending: false);
    return rows.map((r) => LandlordApplication.fromMap(r)).toList();
  });

  /// Returns approved_active / approved_waiting / rejected.
  static Future<String> reviewApplication(String id, bool approve, String note) =>
      _run(() async {
        final r = await _db.rpc(
          'admin_review_application',
          params: {'p_id': id, 'p_approve': approve, 'p_note': note},
        );
        return r.toString();
      });

  /// A temporary link (10 minutes) to one uploaded document.
  static Future<String> documentUrl(String path) => _run(
    () => _db.storage.from('landlord-docs').createSignedUrl(path, 600),
  );

  // ----- listings -----
  /// [filter] = pending | approved | rejected
  static Future<List<AdminListing>> listings(String filter) => _run(() async {
    var q = _db.from('properties').select();
    q = switch (filter) {
      'approved' => q.eq('is_approved', true),
      'rejected' => q.eq('is_approved', false).not('rejection_reason', 'is', null),
      _ => q.eq('is_approved', false).isFilter('rejection_reason', null),
    };
    final rows = await q.order('created_at', ascending: false);
    return rows
        .map(
          (r) => AdminListing(
            Property.fromMap(r),
            (r['is_approved'] as bool?) ?? false,
            r['rejection_reason'] as String?,
          ),
        )
        .toList();
  });

  /// Saves the decision, then emails the landlord (approved / rejected).
  /// Returns null when the email went out, otherwise the reason it did not
  /// (the decision itself is always saved first).
  static Future<String?> reviewListing(String id, bool approve, String reason) =>
      _run(() async {
        await _db.rpc(
          'admin_review_property',
          params: {'p_id': id, 'p_approve': approve, 'p_reason': reason},
        );
        return _sendEmail('report-email', {
          'event': 'listing_review',
          'property_id': id,
        });
      });

  /// Calls an email Edge Function. null = sent, otherwise a readable reason.
  static Future<String?> _sendEmail(String fn, Map<String, dynamic> body) async {
    try {
      await _db.functions.invoke(fn, body: body);
      return null;
    } on sb.FunctionException catch (e) {
      final d = e.details;
      if (e.status == 404) {
        return 'the "$fn" function is not deployed (supabase functions deploy $fn)';
      }
      if (d is Map && d['error'] != null) return '${d['error']}';
      return d?.toString() ?? 'email function error ${e.status}';
    } catch (e) {
      final m = e.toString();
      if (m.contains('Failed to fetch') || m.contains('ClientException')) {
        return 'could not reach the "$fn" function. It is probably not deployed yet '
            '(Supabase > Edge Functions) or its name is different.';
      }
      return m;
    }
  }

  static Future<void> removeListing(String id) => _run(() async {
    await _db.rpc('admin_remove_property', params: {'p_id': id});
  });

  // ----- users -----
  static Future<List<AdminUser>> users(String query) => _run(() async {
    dynamic rows;
    try {
      rows = await _db.rpc(
        'admin_list_users_v2',
        params: {'p_query': query.trim(), 'p_limit': 500},
      );
    } on sb.PostgrestException {
      // schema_v2_accounts_bookings.sql not run yet: old list, no activity info.
      rows = await _db.rpc(
        'admin_list_users',
        params: {'p_query': query.trim(), 'p_limit': 200},
      );
    }
    return (rows as List)
        .map((r) => AdminUser.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  });

  /// How many accounts have the landlord role right now.
  static Future<int> landlordCount() => _run(() async {
    final rows = await _db.rpc(
      'admin_list_users',
      params: {'p_query': '', 'p_limit': 1000},
    );
    return (rows as List).where((r) => (r as Map)['role'] == 'landlord').length;
  });

  static Future<void> setBan(String userId, bool ban, String reason) => _run(() async {
    await _db.rpc(
      'admin_set_ban',
      params: {'p_user': userId, 'p_ban': ban, 'p_reason': reason},
    );
  });

  /// Deactivate (false) or activate back (true) an account.
  static Future<void> setActive(String userId, bool active) => _run(() async {
    await _db.rpc('admin_set_active', params: {'p_user': userId, 'p_active': active});
  });

  /// Deletes an account that has not signed in for [days] days.
  static Future<void> deleteInactive(String userId, {int days = 365}) =>
      _run(() async {
        await _db.rpc(
          'admin_delete_inactive_user',
          params: {'p_user': userId, 'p_days': days},
        );
      });

  // ----- reports (unban / reactivation requests) -----
  /// [status] = pending | approved | rejected
  static Future<List<AccountReport>> reports(String status) => _run(() async {
    final rows = await _db.rpc('admin_list_reports', params: {'p_status': status});
    return (rows as List)
        .map((r) => AccountReport.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  });

  /// Approving unbans / reactivates the account. Then the person is emailed.
  /// Returns null when the email went out, otherwise the reason it did not
  /// (the review itself is saved either way).
  static Future<String?> reviewReport(String id, bool approve, String note) =>
      _run(() async {
        await _db.rpc(
          'admin_review_report',
          params: {'p_id': id, 'p_approve': approve, 'p_note': note},
        );
        return _sendEmail('report-email', {'report_id': id});
      });
}
