import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_service.dart';
import 'auth_service.dart' show AppUser, AuthException;
import 'dialogs.dart' show noticeDialog;
import 'home_pages.dart' show toast;
import 'property_detail_page.dart';
import 'rental_flow.dart' show confirmDialog;
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';

const _amber = Color(0xFFD97706);
const _green = Color(0xFF16A34A);
const _red = Color(0xFFDC2626);

String _date(DateTime? d) =>
    d == null
        ? ''
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

// ---------------------------------------------------------------------------
// Shared pieces
// ---------------------------------------------------------------------------
class _Header extends StatelessWidget {
  final String title, subtitle;
  const _Header(this.title, this.subtitle);

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.fromLTRB(
      20,
      MediaQuery.of(context).padding.top + 16,
      20,
      18,
    ),
    decoration: const BoxDecoration(gradient: kGradient),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
      ],
    ),
  );
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill(this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color.withAlpha(30),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );
}

Widget _card(BuildContext c, {required Widget child}) => Container(
  margin: const EdgeInsets.only(bottom: 12),
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: c.card,
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: c.line),
  ),
  child: child,
);

Widget _info(IconData icon, String text) => Padding(
  padding: const EdgeInsets.only(top: 4),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 15, color: kMuted),
      const SizedBox(width: 6),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
    ],
  ),
);

/// Asks for a written reason (used for reject / ban). Returns null if cancelled.
Future<String?> askReason(
  BuildContext context, {
  required String title,
  required String message,
  required String hint,
  required String confirm,
}) => showDialog<String>(
  context: context,
  builder: (_) => _ReasonDialog(title, message, hint, confirm),
);

class _ReasonDialog extends StatefulWidget {
  final String title, message, hint, confirm;
  const _ReasonDialog(this.title, this.message, this.hint, this.confirm);
  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _c = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.message, style: const TextStyle(fontSize: 13, height: 1.4)),
        const SizedBox(height: 12),
        TextField(
          controller: _c,
          minLines: 2,
          maxLines: 4,
          autofocus: true,
          decoration: InputDecoration(hintText: widget.hint, errorText: _err),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: _red,
          minimumSize: const Size(100, 42),
        ),
        onPressed: () {
          final t = _c.text.trim();
          if (t.length < 3) {
            setState(() => _err = 'Please write a reason');
            return;
          }
          Navigator.pop(context, t);
        },
        child: Text(widget.confirm),
      ),
    ],
  );
}

/// Loads a list, shows loading / error / empty states, and supports pull to refresh.
class _AsyncList<T> extends StatefulWidget {
  final Future<List<T>> Function() load;
  final Widget Function(BuildContext, T, Future<void> Function() reload) item;
  final IconData emptyIcon;
  final String emptyText;
  const _AsyncList({
    super.key,
    required this.load,
    required this.item,
    required this.emptyIcon,
    required this.emptyText,
  });
  @override
  State<_AsyncList<T>> createState() => _AsyncListState<T>();
}

class _AsyncListState<T> extends State<_AsyncList<T>> {
  List<T> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_items.isEmpty) setState(() => _loading = true);
    try {
      final r = await widget.load();
      if (mounted) {
        setState(() {
          _items = r;
          _error = null;
        });
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(_error!, _load);
    if (_items.isEmpty) return EmptyState(widget.emptyIcon, widget.emptyText);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [for (final i in _items) widget.item(context, i, _load)],
      ),
    );
  }
}

class _ThreeTabs extends StatelessWidget {
  final String title, subtitle;
  final List<String> labels;
  final List<Widget> pages;
  const _ThreeTabs(this.title, this.subtitle, this.labels, this.pages);

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: labels.length,
    child: Column(
      children: [
        _Header(title, subtitle),
        Material(
          color: context.card,
          child: TabBar(tabs: [for (final l in labels) Tab(text: l)]),
        ),
        Expanded(child: TabBarView(children: pages)),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Dashboard
// ---------------------------------------------------------------------------
class AdminDashboardTab extends StatefulWidget {
  final AppUser user;
  final void Function(int tab) onGo;
  const AdminDashboardTab(this.user, {super.key, required this.onGo});
  @override
  State<AdminDashboardTab> createState() => _AdminDashboardTabState();
}

class _AdminDashboardTabState extends State<AdminDashboardTab> {
  AdminStats _s = const AdminStats();
  int _landlords = 0;
  bool _loading = true;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    shellTab.addListener(_onTab);
    _load();
    // Keep the numbers fresh while the console stays open.
    _poll = Timer.periodic(const Duration(seconds: 20), (_) {
      if (shellTab.value == 0) _load();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    shellTab.removeListener(_onTab);
    super.dispose();
  }

  void _onTab() {
    if (shellTab.value == 0) _load(); // refresh the numbers when you come back
  }

  Future<void> _load() async {
    try {
      final s = await AdminService.stats();
      var landlords = _landlords;
      try {
        landlords = await AdminService.landlordCount();
      } on AuthException {
        // keep the last known number
      }
      if (mounted) {
        setState(() {
          _s = s;
          _landlords = landlords;
          _error = null;
        });
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _stat(IconData icon, String label, int n, Color color, int? goTo) =>
      Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: goTo == null ? null : () => widget.onGo(goTo),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: color),
                const SizedBox(height: 10),
                Text('$n', style: kHead.copyWith(color: color)),
                Text(
                  label,
                  style: const TextStyle(fontSize: 12, color: kMuted),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _Header('Admin console', 'Signed in as ${widget.user.username}'),
      Expanded(
        child:
            _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? ErrorState(_error!, _load)
                : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text('Needs your attention', style: kSub),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _stat(
                            Icons.how_to_reg_rounded,
                            'Landlord requests',
                            _s.pendingApplications,
                            _amber,
                            1,
                          ),
                          const SizedBox(width: 12),
                          _stat(
                            Icons.rate_review_rounded,
                            'Listings to review',
                            _s.pendingListings,
                            _amber,
                            2,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text('Overview', style: kSub),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _stat(
                            Icons.apartment_rounded,
                            'Live listings',
                            _s.liveListings,
                            _green,
                            2,
                          ),
                          const SizedBox(width: 12),
                          _stat(
                            Icons.group_rounded,
                            'Users',
                            _s.users,
                            context.accent,
                            3,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _stat(
                            Icons.home_work_rounded,
                            'Landlords',
                            _landlords,
                            context.accent,
                            3,
                          ),
                          const SizedBox(width: 12),
                          _stat(
                            Icons.gavel_rounded,
                            'Banned users',
                            _s.banned,
                            _red,
                            3,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Landlord requests
// ---------------------------------------------------------------------------
class AdminRequestsTab extends StatelessWidget {
  const AdminRequestsTab({super.key});

  @override
  Widget build(BuildContext context) => _ThreeTabs(
    'Landlord requests',
    'Approve or reject people who applied to rent out property',
    const ['Pending', 'Approved', 'Rejected'],
    [
      for (final s in const ['pending', 'approved', 'rejected'])
        _AsyncList<LandlordApplication>(
          key: ValueKey('app_$s'),
          load: () => AdminService.applications(s),
          item: (c, a, reload) => _ApplicationCard(a, reload),
          emptyIcon: Icons.inbox_outlined,
          emptyText: 'No $s requests',
        ),
    ],
  );
}

class _ApplicationCard extends StatefulWidget {
  final LandlordApplication a;
  final Future<void> Function() reload;
  const _ApplicationCard(this.a, this.reload);
  @override
  State<_ApplicationCard> createState() => _ApplicationCardState();
}

class _ApplicationCardState extends State<_ApplicationCard> {
  bool _busy = false;

  Future<void> _openDoc(String path) async {
    try {
      final url = await AdminService.documentUrl(path);
      final ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && mounted) toast(context, 'Could not open the document');
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _approve() async {
    final a = widget.a;
    final ok = await confirmDialog(
      context,
      title: 'Approve this landlord?',
      icon: Icons.verified_outlined,
      confirm: 'Approve',
      body: Text(
        '${a.businessName} (${a.email}) will get landlord access and can post listings.',
        textAlign: TextAlign.center,
      ),
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      final r = await AdminService.reviewApplication(a.id, true, '');
      if (!mounted) return;
      toast(
        context,
        r == 'approved_active'
            ? 'Approved. They are a landlord now.'
            : 'Approved. This email has no account yet: they become a landlord when they register and log in.',
      );
      await widget.reload();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final reason = await askReason(
      context,
      title: 'Reject this request',
      message: 'Write why it was rejected. It is saved with the request.',
      hint: 'For example: documents are unclear',
      confirm: 'Reject',
    );
    if (reason == null) return;
    setState(() => _busy = true);
    try {
      await AdminService.reviewApplication(widget.a.id, false, reason);
      if (!mounted) return;
      toast(context, 'Request rejected');
      await widget.reload();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.a;
    final pending = a.status == 'pending';
    return _card(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  a.businessName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              _Pill(a.status[0].toUpperCase() + a.status.substring(1), switch (a
                  .status) {
                'approved' => _green,
                'rejected' => _red,
                _ => _amber,
              }),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              a.businessType,
              if (a.registrationNo.isNotEmpty) 'Reg. ${a.registrationNo}',
            ].where((s) => s.isNotEmpty).join(' · '),
            style: const TextStyle(fontSize: 12, color: kMuted),
          ),
          _info(Icons.person_outline_rounded, a.contactName),
          _info(Icons.mail_outline_rounded, a.email),
          _info(Icons.phone_outlined, a.phone),
          if (a.address.isNotEmpty) _info(Icons.place_outlined, a.address),
          if (a.description.isNotEmpty)
            _info(Icons.notes_rounded, a.description),
          if (a.createdAt != null)
            _info(Icons.event_outlined, 'Submitted ${_date(a.createdAt)}'),
          if (a.adminNote.isNotEmpty)
            _info(Icons.comment_outlined, 'Admin note: ${a.adminNote}'),
          if (a.documents.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (var i = 0; i < a.documents.length; i++)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: () => _openDoc(a.documents[i]),
                    icon: const Icon(Icons.attach_file_rounded, size: 16),
                    label: Text('Document ${i + 1}'),
                  ),
              ],
            ),
          ],
          if (pending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      foregroundColor: _red,
                      side: const BorderSide(color: _red),
                    ),
                    onPressed: _busy ? null : _reject,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      backgroundColor: _green,
                    ),
                    onPressed: _busy ? null : _approve,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Listings
// ---------------------------------------------------------------------------
class AdminListingsTab extends StatelessWidget {
  const AdminListingsTab({super.key});

  @override
  Widget build(BuildContext context) => _ThreeTabs(
    'Listings',
    'Review new listings, remove bad ones',
    const ['To review', 'Live', 'Rejected'],
    [
      for (final s in const ['pending', 'approved', 'rejected'])
        _AsyncList<AdminListing>(
          key: ValueKey('lst_$s'),
          load: () => AdminService.listings(s),
          item: (c, l, reload) => _ListingCard(l, reload),
          emptyIcon: Icons.apartment_outlined,
          emptyText: switch (s) {
            'pending' => 'Nothing waiting for review',
            'approved' => 'No live listings',
            _ => 'No rejected listings',
          },
        ),
    ],
  );
}

class _ListingCard extends StatefulWidget {
  final AdminListing l;
  final Future<void> Function() reload;
  const _ListingCard(this.l, this.reload);
  @override
  State<_ListingCard> createState() => _ListingCardState();
}

class _ListingCardState extends State<_ListingCard> {
  bool _busy = false;

  /// True when the job went through (so the detail page can close).
  Future<bool> _do(Future<void> Function() job, String done) async {
    setState(() => _busy = true);
    try {
      await job();
      if (!mounted) return true;
      toast(context, done);
      await widget.reload();
      return true;
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Saves the decision and emails the landlord. If only the email fails the
  /// decision still stands and the admin is told why.
  Future<bool> _review(bool approve, String reason) async {
    final p = widget.l.property;
    setState(() => _busy = true);
    try {
      final emailError = await AdminService.reviewListing(p.id, approve, reason);
      if (!mounted) return true;
      toast(
        context,
        emailError == null
            ? (approve
                ? 'Listing approved. The landlord was emailed.'
                : 'Listing rejected. The landlord was emailed.')
            : (approve ? 'Listing approved' : 'Listing rejected') +
                ', but the email could not be sent.',
      );
      if (emailError != null) {
        await noticeDialog(
          context,
          title: 'Saved, email not sent',
          message: 'The decision was saved, but the landlord was not emailed:\n\n$emailError',
          icon: Icons.mail_outline_rounded,
        );
      }
      if (mounted) await widget.reload();
      return true;
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _approve() async {
    final p = widget.l.property;
    final ok = await confirmDialog(
      context,
      title: 'Approve this listing?',
      icon: Icons.check_circle_outline_rounded,
      confirm: 'Approve',
      body: Text(
        '"${p.title}" will be visible to all customers and the landlord will be emailed.',
        textAlign: TextAlign.center,
      ),
    );
    if (!ok) return false;
    return _review(true, '');
  }

  Future<bool> _reject() async {
    final p = widget.l.property;
    final reason = await askReason(
      context,
      title: 'Reject this listing',
      message: 'The landlord will see this reason on their listing and in an email.',
      hint: 'For example: photos do not match the description',
      confirm: 'Reject',
    );
    if (reason == null) return false;
    return _review(false, reason);
  }

  /// True when the listing was removed (so the detail page can close).
  Future<bool> _remove() async {
    final p = widget.l.property;
    final ok = await confirmDialog(
      context,
      title: 'Remove this listing?',
      icon: Icons.delete_outline_rounded,
      confirm: 'Remove',
      danger: true,
      body: Text(
        '"${p.title}" will be deleted for good.',
        textAlign: TextAlign.center,
      ),
    );
    if (!ok) return false;
    return _do(() => AdminService.removeListing(p.id), 'Listing removed');
  }

  Future<void> _banLandlord() async {
    final p = widget.l.property;
    final id = p.landlordId;
    if (id == null) return;
    final reason = await askReason(
      context,
      title: 'Ban this landlord',
      message:
          'They are logged out, cannot sign in again, and all their listings are hidden.',
      hint: 'Reason (shown to them when they try to log in)',
      confirm: 'Ban',
    );
    if (reason != null) {
      _do(() => AdminService.setBan(id, true, reason), 'Landlord banned');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    final p = l.property;
    final pending = !l.approved && l.rejectionReason == null;
    return _card(
      context,
      child: Column(
        children: [
          InkWell(
            onTap:
                () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder:
                        (_) => PropertyDetailPage(
                          p,
                          // Same buttons as the list row:
                          // To review -> Reject + Approve, Live -> Remove,
                          // Rejected -> Remove + Approve.
                          onApprove: l.approved ? null : _approve,
                          onReject: pending ? _reject : null,
                          onRemove: pending ? null : _remove,
                        ),
                  ),
                ),
            child: Row(
              children: [
                SizedBox(
                  width: 86,
                  height: 86,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: PropertyThumb(p.imageUrl),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        p.city,
                        style: const TextStyle(fontSize: 12, color: kMuted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${money(p.price)} / month',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: context.accent,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _Pill(
                        l.approved
                            ? 'Live'
                            : (pending ? 'To review' : 'Rejected'),
                        l.approved ? _green : (pending ? _amber : _red),
                      ),
                    ],
                  ),
                ),
                if (p.landlordId != null)
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'ban') _banLandlord();
                    },
                    itemBuilder:
                        (_) => const [
                          PopupMenuItem(
                            value: 'ban',
                            child: Text('Ban landlord'),
                          ),
                        ],
                  ),
              ],
            ),
          ),
          if ((p.contactName ?? '').isNotEmpty ||
              (p.contactPhone ?? '').isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: _info(
                Icons.person_outline_rounded,
                [
                  p.contactName,
                  p.contactPhone,
                ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
              ),
            ),
          if (l.rejectionReason != null)
            Align(
              alignment: Alignment.centerLeft,
              child: _info(
                Icons.comment_outlined,
                'Reason: ${l.rejectionReason}',
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (!l.approved && !pending || l.approved)
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      foregroundColor: _red,
                      side: const BorderSide(color: _red),
                    ),
                    onPressed: _busy ? null : _remove,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Remove'),
                  ),
                ),
              if (pending)
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      foregroundColor: _red,
                      side: const BorderSide(color: _red),
                    ),
                    onPressed: _busy ? null : _reject,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                  ),
                ),
              if (!l.approved) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      backgroundColor: _green,
                    ),
                    onPressed: _busy ? null : _approve,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Users (ban / unban)
// ---------------------------------------------------------------------------
const _inactiveDays =
    180; // "not active for too long": enables the Delete button

class AdminUsersTab extends StatelessWidget {
  const AdminUsersTab({super.key});

  @override
  Widget build(BuildContext context) => _ThreeTabs(
    'Users',
    'Accounts, bans and requests to come back',
    const ['Accounts', 'Reports', 'Reviewed'],
    [
      const _AccountsPane(),
      _AsyncList<AccountReport>(
        key: const ValueKey('rep_pending'),
        load: () => AdminService.reports('pending'),
        item: (c, r, reload) => _ReportCard(r, reload),
        emptyIcon: Icons.mark_email_read_outlined,
        emptyText: 'No reports waiting',
      ),
      _AsyncList<AccountReport>(
        key: const ValueKey('rep_done'),
        load:
            () async => [
              ...await AdminService.reports('approved'),
              ...await AdminService.reports('rejected'),
            ]..sort(
              (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
                a.createdAt ?? DateTime(0),
              ),
            ),
        item: (c, r, reload) => _ReportCard(r, reload),
        emptyIcon: Icons.history_rounded,
        emptyText: 'Nothing reviewed yet',
      ),
    ],
  );
}

class _AccountsPane extends StatefulWidget {
  const _AccountsPane();
  @override
  State<_AccountsPane> createState() => _AccountsPaneState();
}

class _AccountsPaneState extends State<_AccountsPane> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _filter =
      'all'; // all | customer | landlord | banned | deactivated | inactive
  int _version = 0; // changes to force the list to reload

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _version++);
    });
  }

  Future<List<AdminUser>> _load() async {
    final all = await AdminService.users(_search.text);
    return all.where((u) {
      return switch (_filter) {
        'customer' => u.role == 'customer',
        'landlord' => u.role == 'landlord',
        'banned' => u.banned,
        'deactivated' => u.deactivated,
        'inactive' => u.inactiveFor(_inactiveDays) && u.role != 'admin',
        _ => true,
      };
    }).toList();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: TextField(
          controller: _search,
          onChanged: _onSearch,
          decoration: const InputDecoration(
            hintText: 'Search username or email',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
      ),
      SizedBox(
        height: 46,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (final (id, label) in const [
              ('all', 'All'),
              ('customer', 'Customers'),
              ('landlord', 'Landlords'),
              ('banned', 'Banned'),
              ('deactivated', 'Deactivated'),
              ('inactive', 'Inactive'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _filter == id,
                  onSelected:
                      (_) => setState(() {
                        _filter = id;
                        _version++;
                      }),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: _AsyncList<AdminUser>(
          key: ValueKey('users_$_version'),
          load: _load,
          item: (c, u, reload) => _UserCard(u, reload),
          emptyIcon: Icons.person_search_outlined,
          emptyText: 'No users found',
        ),
      ),
    ],
  );
}

class _UserCard extends StatefulWidget {
  final AdminUser u;
  final Future<void> Function() reload;
  const _UserCard(this.u, this.reload);
  @override
  State<_UserCard> createState() => _UserCardState();
}

class _UserCardState extends State<_UserCard> {
  bool _busy = false;

  Future<void> _ban() async {
    final u = widget.u;
    final reason = await askReason(
      context,
      title: 'Ban ${u.username}?',
      message:
          'They are logged out right away and cannot sign in again. '
          'If they are a landlord, their listings are hidden.',
      hint: 'Reason (shown to them when they try to log in)',
      confirm: 'Ban user',
    );
    if (reason == null) return;
    await _run(
      () => AdminService.setBan(u.id, true, reason),
      '${u.username} was banned',
    );
  }

  Future<void> _unban() async {
    final u = widget.u;
    final ok = await confirmDialog(
      context,
      title: 'Unban ${u.username}?',
      icon: Icons.lock_open_rounded,
      confirm: 'Unban',
      body: const Text(
        'They can sign in again. Listings that were hidden stay hidden until the landlord switches them back on.',
        textAlign: TextAlign.center,
      ),
    );
    if (ok)
      await _run(
        () => AdminService.setBan(u.id, false, ''),
        '${u.username} was unbanned',
      );
  }

  Future<void> _deactivate() async {
    final u = widget.u;
    final ok = await confirmDialog(
      context,
      title: 'Deactivate ${u.username}?',
      icon: Icons.pause_circle_outline_rounded,
      confirm: 'Deactivate',
      body: const Text(
        'They cannot sign in until an admin activates the account again.',
        textAlign: TextAlign.center,
      ),
    );
    if (ok)
      await _run(
        () => AdminService.setActive(u.id, false),
        '${u.username} was deactivated',
      );
  }

  Future<void> _activate() async {
    final u = widget.u;
    final ok = await confirmDialog(
      context,
      title: 'Activate ${u.username}?',
      icon: Icons.play_circle_outline_rounded,
      confirm: 'Activate',
      body: Text(
        u.deactivatedBy == 'user'
            ? 'This person deactivated their own account. They can sign in again.'
            : 'They can sign in again.',
        textAlign: TextAlign.center,
      ),
    );
    if (ok)
      await _run(
        () => AdminService.setActive(u.id, true),
        '${u.username} was activated',
      );
  }

  Future<void> _delete() async {
    final u = widget.u;
    final ok = await confirmDialog(
      context,
      title: 'Delete ${u.username}?',
      icon: Icons.delete_forever_rounded,
      confirm: 'Delete forever',
      body: Text(
        'This account has not been used for $_inactiveDays+ days. '
        'It and its data will be removed for good. This cannot be undone.',
        textAlign: TextAlign.center,
      ),
    );
    if (ok) {
      await _run(
        () => AdminService.deleteInactive(u.id, days: _inactiveDays),
        '${u.username} was deleted',
      );
    }
  }

  Future<void> _run(Future<void> Function() job, String done) async {
    setState(() => _busy = true);
    try {
      await job();
      if (!mounted) return;
      toast(context, done);
      await widget.reload();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final isAdmin = u.role == 'admin';
    final stale = !isAdmin && u.inactiveFor(_inactiveDays);
    final roleColor = switch (u.role) {
      'admin' => const Color(0xFF7C3AED),
      'landlord' => context.accent,
      _ => kMuted,
    };
    return _card(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: u.banned ? _red : kPrimary,
                child: Text(
                  u.username.isEmpty ? '?' : u.username[0].toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u.username,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      u.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: kMuted),
                    ),
                  ],
                ),
              ),
              _Pill(u.role[0].toUpperCase() + u.role.substring(1), roleColor),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Pill(
                u.deactivated ? 'Deactivated' : 'Active',
                u.deactivated ? _amber : _green,
              ),
              if (u.deactivated)
                Text(
                  u.deactivatedBy == 'admin' ? 'by an admin' : 'by the user',
                  style: const TextStyle(fontSize: 12, color: kMuted),
                ),
              Text(
                u.lastSignIn == null
                    ? 'Never signed in'
                    : 'Last sign-in ${_date(u.lastSignIn)}',
                style: TextStyle(fontSize: 12, color: stale ? _red : kMuted),
              ),
            ],
          ),
          if (u.banned) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const _Pill('Banned', _red),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    u.banReason,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ],
          if (!isAdmin) ...[
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (stale)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      foregroundColor: _red,
                      side: const BorderSide(color: _red),
                    ),
                    onPressed: _busy ? null : _delete,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Delete (inactive)'),
                  ),
                u.deactivated
                    ? OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                      ),
                      onPressed: _busy ? null : _activate,
                      icon: const Icon(
                        Icons.play_circle_outline_rounded,
                        size: 18,
                      ),
                      label: const Text('Activate'),
                    )
                    : OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                      ),
                      onPressed: _busy ? null : _deactivate,
                      icon: const Icon(
                        Icons.pause_circle_outline_rounded,
                        size: 18,
                      ),
                      label: const Text('Deactivate'),
                    ),
                u.banned
                    ? OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                      ),
                      onPressed: _busy ? null : _unban,
                      icon: const Icon(Icons.lock_open_rounded, size: 18),
                      label: const Text('Unban'),
                    )
                    : OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        foregroundColor: _red,
                        side: const BorderSide(color: _red),
                      ),
                      onPressed: _busy ? null : _ban,
                      icon: const Icon(Icons.gavel_rounded, size: 18),
                      label: const Text('Ban'),
                    ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Reports: unban / reactivation requests sent by users
// ---------------------------------------------------------------------------
class _ReportCard extends StatefulWidget {
  final AccountReport r;
  final Future<void> Function() reload;
  const _ReportCard(this.r, this.reload);
  @override
  State<_ReportCard> createState() => _ReportCardState();
}

class _ReportCardState extends State<_ReportCard> {
  bool _busy = false;

  Future<void> _decide(bool approve) async {
    final r = widget.r;
    final what = r.kind == 'unban' ? 'unban' : 'reactivate';
    String note = '';
    if (approve) {
      final ok = await confirmDialog(
        context,
        title: 'Approve this request?',
        icon: Icons.check_circle_outline_rounded,
        confirm: 'Approve',
        body: Text(
          'The account will be ${what}d and ${r.email} will be emailed.',
          textAlign: TextAlign.center,
        ),
      );
      if (!ok) return;
    } else {
      final reason = await askReason(
        context,
        title: 'Reject this request',
        message: '${r.email} will be emailed this note.',
        hint: 'Why the request cannot be approved',
        confirm: 'Reject',
      );
      if (reason == null) return;
      note = reason;
    }
    setState(() => _busy = true);
    try {
      final emailError = await AdminService.reviewReport(r.id, approve, note);
      if (!mounted) return;
      toast(
        context,
        emailError == null
            ? (approve
                ? 'Approved. The user was emailed.'
                : 'Rejected. The user was emailed.')
            : 'Saved, but the email could not be sent.',
      );
      if (emailError != null) {
        await noticeDialog(
          context,
          title: 'Saved, email not sent',
          message: 'The decision was saved, but ${r.email} was not emailed:\n\n$emailError',
          icon: Icons.mail_outline_rounded,
        );
        if (!mounted) return;
      }
      await widget.reload();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final pending = r.status == 'pending';
    return _card(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              _Pill(
                r.kind == 'unban' ? 'Unban' : 'Reactivate',
                r.kind == 'unban' ? _red : _amber,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${r.reasonType} · ${_date(r.createdAt)}',
            style: const TextStyle(fontSize: 12, color: kMuted),
          ),
          const SizedBox(height: 8),
          Text(r.message, style: const TextStyle(fontSize: 13, height: 1.4)),
          if (!pending) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                _Pill(
                  r.status == 'approved' ? 'Approved' : 'Rejected',
                  r.status == 'approved' ? _green : _red,
                ),
                if (r.adminNote.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      r.adminNote,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ],
            ),
          ],
          if (pending) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      foregroundColor: _red,
                      side: const BorderSide(color: _red),
                    ),
                    onPressed: _busy ? null : () => _decide(false),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      backgroundColor: _green,
                    ),
                    onPressed: _busy ? null : () => _decide(true),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
