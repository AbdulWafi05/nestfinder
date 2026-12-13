import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'admin_pages.dart' show askReason;
import 'auth_service.dart' show AuthException;
import 'booking_details.dart';
import 'checkout_page.dart' show CheckoutPage;
import 'dialogs.dart' show confirmDialog;
import 'home_pages.dart' show toast;
import 'profile_service.dart';
import 'rental_flow.dart' show PaymentWaitDialog;
import 'rental_service.dart';
import 'skeleton.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';

enum HistSort { newest, oldest, high, low }

class HistFilters {
  String? status; // null = all
  RangeValues? amount; // null = no amount filter
  HistSort sort = HistSort.newest;

  HistFilters();

  HistFilters copy() => HistFilters()
    ..status = status
    ..amount = amount
    ..sort = sort;

  int get activeCount =>
      (status != null ? 1 : 0) +
      (amount != null ? 1 : 0) +
      (sort != HistSort.newest ? 1 : 0);
}

Color statusColor(String s) => switch (s) {
  'paid' => const Color(0xFF16A34A),
  'cancelled' => const Color(0xFFDC2626),
  _ => const Color(0xFFD97706),
};

/// Filter chip text. 'pending' = waiting for the customer to pay,
/// 'review' = customer chose "pay landlord directly" and the landlord has to
/// confirm it (still 'pending' in the database).
String filterLabel(BuildContext c, String s) => switch (s) {
  'pending' => 'Payment Pending',
  'review' => 'Pending Reviewed',
  'monthly' => 'Pending Monthly Paid',
  _ => statusLabel(c, s),
};

bool matchesStatusFilter(Booking b, String? f) => f == null || b.stage == f;

String statusLabel(BuildContext c, String s) => switch (s) {
  'paid' => c.tr('s_paid'),
  'cancelled' => c.tr('s_cancelled'),
  _ => c.tr('s_pending'),
};

/// Customer: "Transaction record" (their bookings, with Book again).
/// Landlord ([seller] = true): "My sales and progress" (same layout, but each
/// pending payment gets Approve / Cancel buttons instead of Book again).
class HistoryPage extends StatefulWidget {
  final bool seller;
  const HistoryPage({super.key, this.seller = false});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<Booking> _all = [];
  bool _loading = true;
  String? _error;
  final _q = TextEditingController();
  int _period = 0; // 0 = all time, 7 / 14 / 30 / 90 = last N days, -1 = custom
  DateTimeRange? _range;
  HistFilters _f = HistFilters();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      var items = widget.seller
          ? await ProfileService.loadSales()
          : await ProfileService.loadBookings();
      // Customer paid by card but the booking still says pending? Ask Stripe
      // (webhook-independent). Reload once if anything changed.
      if (!widget.seller) {
        var asked = false;
        for (final b in items) {
          if (b.paymentPending && b.paymentMethod == 'stripe') {
            asked = true;
            await RentalService.verifyPayment(b.id);
          }
          for (final i in b.installments) {
            if (b.status == 'paid' && !i.paid && i.hasSession) {
              asked = true;
              await RentalService.verifyPayment(b.id, installmentId: i.id);
            }
          }
        }
        if (asked) items = await ProfileService.loadBookings();
      }
      if (!mounted) return;
      setState(() {
        _all = items;
        _loading = false;
        _error = null;
      });
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          if (!silent) _error = e.message;
        });
      }
    }
  }

  List<Booking> get _shown {
    final q = _q.text.trim().toLowerCase();
    DateTime? from;
    DateTime? to; // exclusive
    if (_period > 0) {
      from = DateTime.now().subtract(Duration(days: _period));
    } else if (_period == -1 && _range != null) {
      final r = _range!;
      from = DateTime(r.start.year, r.start.month, r.start.day);
      to = DateTime(r.end.year, r.end.month, r.end.day).add(const Duration(days: 1));
    }

    final list = _all.where((b) {
      if (q.isNotEmpty) {
        final hay = '${b.title} ${b.city} ${b.reference}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      if (from != null && b.createdAt.isBefore(from)) return false;
      if (to != null && !b.createdAt.isBefore(to)) return false;
      if (!matchesStatusFilter(b, _f.status)) return false;
      final a = _f.amount;
      if (a != null && (b.amount < a.start || b.amount > a.end)) return false;
      return true;
    }).toList();

    if (_f.sort == HistSort.oldest) {
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    } else if (_f.sort == HistSort.high) {
      list.sort((a, b) => b.amount.compareTo(a.amount));
    } else if (_f.sort == HistSort.low) {
      list.sort((a, b) => a.amount.compareTo(b.amount));
    } else {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return list;
  }

  Future<void> _onPeriod(int? v) async {
    if (v == null) return;
    if (v == -1) {
      final now = DateTime.now();
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(now.year, now.month, now.day),
        initialDateRange: _range,
      );
      if (r != null && mounted) {
        setState(() {
          _period = -1;
          _range = r;
        });
      }
    } else {
      setState(() => _period = v);
    }
  }

  Future<void> _openFilters() async {
    var lo = 0.0, hi = 1000.0;
    if (_all.isNotEmpty) {
      final amounts = _all.map((b) => b.amount);
      lo = (amounts.reduce(math.min) / 100).floor() * 100.0;
      hi = (amounts.reduce(math.max) / 100).ceil() * 100.0;
      if (hi <= lo) hi = lo + 100;
    }
    final result = await showModalBottomSheet<HistFilters>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _HistFilterSheet(initial: _f, lo: lo, hi: hi),
    );
    if (result != null && mounted) setState(() => _f = result);
  }

  Future<void> _rebook(Booking b) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RebookSheet(b),
    );
    if (done == true && mounted) {
      toast(context, context.tr('rebook_done'));
      _load(silent: true);
    }
  }

  // ---- Landlord actions ----
  /// Landlord approves: the customer paid online or says they paid directly.
  Future<void> _approvePayment(Booking b) async {
    final ok = await confirmDialog(
      context,
      title: 'Approve this booking?',
      icon: Icons.check_circle_outline_rounded,
      confirm: 'Approve',
      body: Text(
        b.paidOnline
            ? 'The customer already paid ${money(b.amount)} online for booking '
                '${b.reference}. Approving confirms the booking.'
            : 'Confirm that you received ${money(b.amount)} for booking '
                '${b.reference}. The customer is told their payment was confirmed.',
        textAlign: TextAlign.center,
      ),
    );
    if (!ok || !mounted) return;
    try {
      await RentalService.landlordMarkPaid(b.id);
      if (!mounted) return;
      toast(context, 'Approved. The customer was notified.');
      _load(silent: true);
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  /// Cancels / rejects the booking. If the customer paid ONLINE, the first
  /// payment is refunded on Stripe first.
  Future<void> _cancelPayment(Booking b) async {
    final moneyTaken = b.status == 'paid' || b.paidOnline;
    final online = moneyTaken && (b.paidOnline || b.paymentMethod == 'stripe');
    final reason = await askReason(
      context,
      title: moneyTaken ? 'Cancel and refund?' : 'Cancel this booking?',
      message: online
          ? 'The customer is refunded ${money(b.amount)} to their original payment '
              'method (5-10 working days) and told why.'
          : moneyTaken
          ? 'This was paid directly to you, so please return the money to the customer yourself. They are told why.'
          : 'The customer is told why the booking was cancelled.',
      hint: 'Reason for the customer',
      confirm: moneyTaken ? 'Cancel and refund' : 'Cancel booking',
    );
    if (reason == null || !mounted) return;
    try {
      final outcome = await RentalService.landlordCancel(b.id, paid: moneyTaken, reason: reason);
      if (!mounted) return;
      toast(
        context,
        outcome == 'refunded'
            ? 'Cancelled and refunded. The customer was notified.'
            : 'Booking cancelled. The customer was notified.',
      );
      _load(silent: true);
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  // ---- Customer actions on a pending booking ----
  Future<void> _payNow(Booking b) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CheckoutPage(
          hold: RentalHold(b.id, b.reference, b.amount),
          title: b.title,
        ),
      ),
    );
    if (mounted) _load(silent: true);
  }

  /// Pays one later month of an approved booking on Stripe.
  Future<void> _payMonth(Booking b, Installment i) async {
    try {
      final url = await RentalService.checkoutUrl(b.id, installmentId: i.id);
      final opened = await RentalService.openCheckout(url);
      if (!opened) throw const AuthException('Could not open the payment page.');
      if (!mounted) return;
      final result = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PaymentWaitDialog(
          RentalHold(b.id, b.reference, i.amount),
          url,
          installmentId: i.id,
          label: 'Month ${i.monthNo}',
        ),
      );
      if (!mounted) return;
      if (result == 'paid') {
        toast(context, 'Month ${i.monthNo} paid. Thank you!');
      } else if (result != 'user') {
        toast(context, 'Payment not confirmed yet. Open this booking again to check.');
      }
      _load(silent: true);
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  /// Cancel while the booking is pending (including "Pending Reviewed").
  /// The customer writes why; the landlord receives that message.
  Future<void> _customerCancel(Booking b) async {
    final reason = await askReason(
      context,
      title: 'Cancel this booking?',
      message:
          'Booking ${b.reference} will be cancelled and the dates released. '
          '${b.paidOnline ? 'Your online payment of ${money(b.amount)} is refunded to your original payment method (5-10 working days). ' : ''}'
          'Tell the landlord why: they will receive your message.',
      hint: 'Reason for the landlord',
      confirm: 'Cancel booking',
    );
    if (reason == null || !mounted) return;
    try {
      await RentalService.cancelRental(
        b.id,
        reason: reason,
        paidOnline: b.paidOnline,
      );
      if (!mounted) return;
      toast(
        context,
        b.paidOnline
            ? 'Booking cancelled and your payment is being refunded.'
            : 'Booking cancelled. The landlord was told why.',
      );
      _load(silent: true);
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Widget _info(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: kMuted),
      const SizedBox(width: 4),
      Text(text, style: const TextStyle(fontSize: 12, color: kMuted)),
    ],
  );

  Widget _card(Booking b) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: context.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showBookingDetails(context, b, seller: widget.seller),
        child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    b.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),
                BookingStatusChip(b),
              ],
            ),
            const SizedBox(height: 2),
            Text(b.city, style: const TextStyle(fontSize: 12, color: kMuted)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                _info(Icons.receipt_long_outlined, context.date(b.createdAt)),
                _info(
                  Icons.event_outlined,
                  '${context.tr('starts')} ${context.date(b.startDate)}',
                ),
                _info(
                  Icons.timelapse_rounded,
                  context.trn('months_n', {'n': '${b.months}'}),
                ),
                _info(Icons.tag_rounded, '${context.tr('ref')} ${b.reference}'),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  money(b.amount),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const Spacer(),
                if (!widget.seller && b.status != 'pending')
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: () => _rebook(b),
                    icon: const Icon(Icons.replay_rounded, size: 16),
                    label: Text(context.tr('book_again')),
                  ),
              ],
            ),
            if (b.paymentMethod != null || b.refundStatus == 'refunded' || b.cancelReason.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  if (b.paymentMethod != null)
                    _info(
                      b.paymentMethod == 'stripe' ? Icons.credit_card_rounded : Icons.handshake_outlined,
                      b.paymentMethod == 'stripe'
                          ? (b.paidOnline || b.status == 'paid' ? 'Paid online' : 'Online payment')
                          : 'Pay landlord directly',
                    ),
                  if (b.refundStatus == 'refunded')
                    _info(Icons.undo_rounded, 'Refunded'),
                  if (b.status == 'cancelled' && b.cancelReason.isNotEmpty)
                    _info(Icons.comment_outlined, b.cancelReason),
                ],
              ),
            ],
            // Customer, booking still pending.
            //  - Paid online, or chose "pay the landlord directly": nothing left to
            //    pay. The status reads "Pending Reviewed"; only Cancel remains.
            //  - Not paid yet: finish paying, or cancel.
            if (!widget.seller && b.status == 'pending') ...[
              const SizedBox(height: 12),
              if (b.underReview) ...[
                Text(
                  b.paidOnline
                      ? 'Payment received. Waiting for the landlord to review and approve your booking.'
                      : 'Waiting for the landlord to confirm your direct payment.',
                  style: const TextStyle(fontSize: 12, color: kMuted),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                      onPressed: () => _customerCancel(b),
                      child: const Text('Cancel booking'),
                    ),
                  ),
                  if (b.paymentPending) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 38)),
                        onPressed: () => _payNow(b),
                        child: const Text('Pay now'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            // Approved, later months still to pay.
            if (b.monthlyPending) ...[
              const SizedBox(height: 12),
              Builder(builder: (_) {
                final next = b.nextInstallment!;
                final done = 1 + b.installments.where((i) => i.paid).length;
                final total = b.installments.length + 1;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$done of $total months paid'
                      '${next.isOpen ? '' : ' · month ${next.monthNo} opens ${context.date(next.dueDate)}'}',
                      style: const TextStyle(fontSize: 12, color: kMuted),
                    ),
                    if (!widget.seller && next.isOpen) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                          onPressed: () => _payMonth(b, next),
                          icon: const Icon(Icons.payments_outlined, size: 18),
                          label: Text('Pay month ${next.monthNo} · ${money(next.amount)}'),
                        ),
                      ),
                    ],
                    if (widget.seller && next.isOpen)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Month ${next.monthNo} is due now. The customer pays it in the app.',
                          style: const TextStyle(fontSize: 12, color: kMuted),
                        ),
                      ),
                  ],
                );
              }),
            ],
            // Landlord: refund + cancel a paid booking.
            if (widget.seller && b.status == 'paid') ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                  ),
                  onPressed: () => _cancelPayment(b),
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('Cancel and refund'),
                ),
              ),
            ],
            // Landlord: reject any pending booking; approve once the customer
            // paid online or said they pay directly ("Pending Reviewed").
            if (widget.seller && b.status == 'pending') ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                      onPressed: () => _cancelPayment(b),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Reject'),
                    ),
                  ),
                  if (b.underReview) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          backgroundColor: const Color(0xFF16A34A),
                        ),
                        onPressed: () => _approvePayment(b),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Approve'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final customLabel = (_period == -1 && _range != null)
        ? '${context.date(_range!.start)} - ${context.date(_range!.end)}'
        : context.tr('p_custom');

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(widget.seller ? 'my_sales' : 'hist_title')),
      ),
      body: PageBody(
        child: _loading
            ? const SkeletonList()
            : _error != null
            ? ErrorState(_error!, _load)
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 12, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: SearchField(
                            controller: _q,
                            hint: context.tr('hist_search'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Badge(
                          isLabelVisible: _f.activeCount > 0,
                          label: Text('${_f.activeCount}'),
                          child: IconButton(
                            tooltip: context.tr('adv_search'),
                            icon: const Icon(Icons.tune_rounded),
                            onPressed: _openFilters,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Quick status tabs (same filter as the advanced search sheet).
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(context.tr('s_all')),
                            selected: _f.status == null,
                            onSelected: (_) => setState(() => _f.status = null),
                          ),
                        ),
                        for (final s in ['pending', 'review', 'monthly', 'paid', 'cancelled'])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(filterLabel(context, s)),
                              selected: _f.status == s,
                              onSelected: (_) => setState(() => _f.status = s),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 18, color: kMuted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButton<int>(
                            isExpanded: true,
                            value: _period,
                            underline: Divider(height: 1, color: context.line),
                            style: TextStyle(
                              fontSize: 14,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                            items: [
                              DropdownMenuItem(value: 0, child: Text(context.tr('p_all'))),
                              DropdownMenuItem(value: 7, child: Text(context.tr('p_7'))),
                              DropdownMenuItem(value: 14, child: Text(context.tr('p_14'))),
                              DropdownMenuItem(value: 30, child: Text(context.tr('p_30'))),
                              DropdownMenuItem(value: 90, child: Text(context.tr('p_90'))),
                              DropdownMenuItem(value: -1, child: Text(customLabel)),
                            ],
                            onChanged: _onPeriod,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _all.isEmpty
                        ? EmptyState(
                            Icons.receipt_long_outlined,
                            context.tr(widget.seller ? 'sales_empty' : 'hist_empty'),
                          )
                        : shown.isEmpty
                        ? EmptyState(Icons.search_off_rounded, context.tr('nothing_match'))
                        : RefreshIndicator(
                            onRefresh: () => _load(silent: true),
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                              children: [for (final b in shown) _card(b)],
                            ),
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withAlpha(30),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        statusLabel(context, status),
        style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

// ---------------- Advanced search sheet ----------------
class _HistFilterSheet extends StatefulWidget {
  final HistFilters initial;
  final double lo, hi;
  const _HistFilterSheet({required this.initial, required this.lo, required this.hi});
  @override
  State<_HistFilterSheet> createState() => _HistFilterSheetState();
}

class _HistFilterSheetState extends State<_HistFilterSheet> {
  late HistFilters f = widget.initial.copy();
  late RangeValues range = f.amount ?? RangeValues(widget.lo, widget.hi);

  String _sortLabel(HistSort s) => switch (s) {
    HistSort.newest => context.tr('sort_newest'),
    HistSort.oldest => context.tr('sort_oldest'),
    HistSort.high => context.tr('sort_amount_high'),
    HistSort.low => context.tr('sort_amount_low'),
  };

  void _apply() {
    f.amount = (range.start == widget.lo && range.end == widget.hi) ? null : range;
    Navigator.of(context).pop(f);
  }

  void _reset() => setState(() {
    f = HistFilters();
    range = RangeValues(widget.lo, widget.hi);
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('adv_search'), style: kSub),
          const SizedBox(height: 14),
          Text(context.tr('status'), style: const TextStyle(fontSize: 12, color: kMuted)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(context.tr('s_all')),
                selected: f.status == null,
                onSelected: (_) => setState(() => f.status = null),
              ),
              for (final s in ['pending', 'review', 'monthly', 'paid', 'cancelled'])
                ChoiceChip(
                  label: Text(filterLabel(context, s)),
                  selected: f.status == s,
                  onSelected: (_) => setState(() => f.status = s),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '${context.tr('amount_range')}: ${money(range.start)} - ${money(range.end)}',
            style: const TextStyle(fontSize: 12, color: kMuted),
          ),
          RangeSlider(
            values: range,
            min: widget.lo,
            max: widget.hi,
            divisions: math.min(100, math.max(1, ((widget.hi - widget.lo) / 100).round())),
            labels: RangeLabels(money(range.start), money(range.end)),
            onChanged: (v) => setState(() => range = v),
          ),
          const SizedBox(height: 8),
          Text(context.tr('sort_by'), style: const TextStyle(fontSize: 12, color: kMuted)),
          DropdownButtonFormField<HistSort>(
            // ignore: deprecated_member_use
            value: f.sort,
            items: [
              for (final s in HistSort.values)
                DropdownMenuItem(value: s, child: Text(_sortLabel(s))),
            ],
            onChanged: (v) => setState(() => f.sort = v ?? f.sort),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: _reset, child: Text(context.tr('reset'))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(onPressed: _apply, child: Text(context.tr('apply'))),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

// ---------------- Book again ----------------
enum _Check { idle, free, taken }

class _RebookSheet extends StatefulWidget {
  final Booking b;
  const _RebookSheet(this.b);
  @override
  State<_RebookSheet> createState() => _RebookSheetState();
}

class _RebookSheetState extends State<_RebookSheet> {
  Property? _prop;
  bool _loading = true, _busy = false;
  String? _error;
  late DateTime _start = _today();
  _Check _check = _Check.idle;
  DateTime? _next;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    if (widget.b.propertyId == null) {
      _loading = false; // the listing was removed
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      _prop = await ProfileService.getProperty(widget.b.propertyId!);
    } on AuthException catch (e) {
      _error = e.message;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final today = _today();
    final d = await showDatePicker(
      context: context,
      initialDate: _start.isBefore(today) ? today : _start,
      firstDate: today,
      lastDate: today.add(const Duration(days: 730)),
    );
    if (d != null && mounted) {
      setState(() {
        _start = d;
        _check = _Check.idle;
        _next = null;
        _error = null;
      });
    }
  }

  Future<void> _checkAvailability() async {
    final p = _prop;
    if (p == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final free = await ProfileService.isFree(p.id, _start, widget.b.months);
      if (!mounted) return;
      if (free) {
        setState(() {
          _check = _Check.free;
          _next = null;
        });
      } else {
        final next = await ProfileService.nextAvailable(p.id, _start, widget.b.months);
        if (!mounted) return;
        setState(() {
          _check = _Check.taken;
          _next = next;
        });
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final p = _prop;
    if (p == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ProfileService.createBooking(p.id, _start, widget.b.months);
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      // For example someone else booked those dates a moment ago.
      if (mounted) {
        setState(() {
          _error = e.message;
          _check = _Check.idle;
          _busy = false;
        });
      }
    }
  }

  Widget _row(String label, String value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 13, color: kMuted))),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 15 : 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    final p = _prop;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('rebook_title'), style: kSub),
            const SizedBox(height: 6),
            Text(b.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(b.city, style: const TextStyle(fontSize: 12, color: kMuted)),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Shimmer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Bone(width: 160, height: 12),
                      SizedBox(height: 10),
                      Bone(width: double.infinity, height: 44, radius: 12),
                    ],
                  ),
                ),
              )
            else if (p == null || !p.available)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _error ?? context.tr('rebook_gone'),
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              )
            else ...[
              _row(
                context.tr('rebook_duration'),
                context.trn('months_n', {'n': '${b.months}'}),
              ),
              _row(
                context.tr('rebook_price'),
                '${money(p.price)} ${context.tr('per_month')}',
              ),
              _row(context.tr('rebook_total'), money(p.price * b.months), bold: true),
              const SizedBox(height: 14),
              Text(context.tr('rebook_start'), style: const TextStyle(fontSize: 12, color: kMuted)),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pickDate,
                icon: const Icon(Icons.event_rounded, size: 18),
                label: Text(context.date(_start)),
              ),
              const SizedBox(height: 12),
              if (_check == _Check.free)
                Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF16A34A)),
                    const SizedBox(width: 8),
                    Text(
                      context.tr('rebook_free'),
                      style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              if (_check == _Check.taken) ...[
                Row(
                  children: [
                    const Icon(Icons.cancel_rounded, size: 18, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('rebook_taken'),
                        style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (_next != null) ...[
                  Text(
                    context.trn('rebook_next', {'date': context.date(_next!)}),
                    style: const TextStyle(fontSize: 13),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() {
                        _start = _next!;
                        _check = _Check.free;
                        _next = null;
                      }),
                      child: Text(context.tr('rebook_use')),
                    ),
                  ),
                ] else
                  Text(context.tr('rebook_none'), style: const TextStyle(fontSize: 13)),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy
                    ? null
                    : (_check == _Check.free ? _confirm : _checkAvailability),
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : Text(
                        _check == _Check.free
                            ? context.tr('rebook_confirm')
                            : context.tr('rebook_check'),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
