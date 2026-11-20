import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_pages.dart' show UField, BusyButton, CheckLine, vEmail;
import 'auth_service.dart' show AuthException;
import 'checkout_page.dart' show CheckoutPage;
import 'dialogs.dart';
import 'validators.dart';
import 'profile_service.dart';
import 'rental_service.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';

export 'dialogs.dart' show confirmDialog, successDialog;

void _snack(BuildContext c, String m) => ScaffoldMessenger.of(
  c,
).showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

const kPurposes = [
  'Study (UTHM / college)',
  'Internship',
  'Work',
  'Family stay',
  'Other',
];

// Pop-ups (confirmDialog / successDialog) live in dialogs.dart.

Widget _kv(String k, String v, {bool bold = false}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 3),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 92,
        child: Text(k, style: const TextStyle(fontSize: 12.5, color: kMuted)),
      ),
      Expanded(
        child: Text(
          v,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    ],
  ),
);

// ====================================================================
// Start / end date picker that respects availability
// ====================================================================
class StayValue {
  final DateTime? start, end;
  final bool? free; // null = not checked yet
  const StayValue({this.start, this.end, this.free});
  bool get complete => start != null && end != null;
}

class StayPicker extends StatefulWidget {
  final String propertyId;
  final ValueChanged<StayValue> onChanged;
  const StayPicker({
    super.key,
    required this.propertyId,
    required this.onChanged,
  });
  @override
  State<StayPicker> createState() => _StayPickerState();
}

class _StayPickerState extends State<StayPicker> {
  List<BusyRange> _busy = [];
  DateTime? _start, _end;
  bool? _free;
  bool _checking = false;
  String? _msg;
  DateTime? _suggest;

  DateTime get _today => dayOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    RentalService.busyRanges(widget.propertyId)
        .then((r) {
          if (mounted) setState(() => _busy = r);
        })
        .catchError((_) {});
  }

  bool _isBusy(DateTime d) => _busy.any((r) => r.covers(dayOnly(d)));

  bool _rangeFree(DateTime s, DateTime e) =>
      _busy.every((r) => e.isBefore(r.start) || s.isAfter(r.end));

  DateTime _firstFreeDay(DateTime from) {
    var d = dayOnly(from);
    for (var i = 0; i < 400 && _isBusy(d); i++) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  /// First busy day after [s]; the stay must end before it.
  DateTime? _nextBusyAfter(DateTime s) {
    DateTime? best;
    for (final r in _busy) {
      if (r.start.isAfter(s) && (best == null || r.start.isBefore(best))) {
        best = r.start;
      }
    }
    return best;
  }

  void _emit() =>
      widget.onChanged(StayValue(start: _start, end: _end, free: _free));

  Future<void> _pickStart() async {
    final first = _today;
    final init = _firstFreeDay(
      _start != null && !_start!.isBefore(first)
          ? _start!
          : first.add(const Duration(days: 1)),
    );
    final d = await showDatePicker(
      context: context,
      helpText: 'Check-in (start date)',
      initialDate: init,
      firstDate: first,
      lastDate: first.add(const Duration(days: 365)),
      selectableDayPredicate: (d) => !_isBusy(d),
    );
    if (d == null) return;
    setState(() {
      _start = dayOnly(d);
      final min = _start!.add(const Duration(days: Quote.minDays - 1));
      if (_end != null && _end!.isBefore(min)) _end = null;
      _msg = null;
    });
    _afterChange();
  }

  Future<void> _pickEnd() async {
    if (_start == null) {
      setState(() => _msg = 'Choose the start date first.');
      return;
    }
    final min = _start!.add(const Duration(days: Quote.minDays - 1));
    final nb = _nextBusyAfter(_start!);
    final limit =
        nb == null
            ? _start!.add(const Duration(days: 730))
            : nb.subtract(const Duration(days: 1));
    if (limit.isBefore(min)) {
      setState(() {
        _msg =
            'Someone else has this place soon after that date, so a '
            '1-month stay is not possible. Try another start date.';
      });
      return;
    }
    var init = _end ?? min;
    if (init.isAfter(limit)) init = limit;
    final d = await showDatePicker(
      context: context,
      helpText: 'Check-out (end date) · minimum 1 month',
      initialDate: init,
      firstDate: min,
      lastDate: limit,
    );
    if (d == null) return;
    setState(() {
      _end = dayOnly(d);
      _msg = null;
    });
    _afterChange();
  }

  Future<void> _afterChange() async {
    _suggest = null;
    if (_start == null || _end == null) {
      _free = null;
      _emit();
      return;
    }
    setState(() {
      _checking = true;
      _free = null;
    });
    _emit();
    try {
      final free = await RentalService.isFree(
        widget.propertyId,
        _start!,
        _end!,
      );
      if (!mounted) return;
      DateTime? alt;
      if (!free) {
        final len = _end!.difference(_start!).inDays;
        var s = _start!;
        for (var i = 0; i < 365; i++) {
          final e = s.add(Duration(days: len));
          if (_rangeFree(s, e)) {
            alt = s;
            break;
          }
          s = s.add(const Duration(days: 1));
        }
      }
      setState(() {
        _free = free;
        _suggest = alt;
        _checking = false;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _msg = e.message;
      });
    }
    _emit();
  }

  Widget _dateBtn(String label, DateTime? d, VoidCallback onTap) => Expanded(
    child: OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        minimumSize: const Size.fromHeight(54),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: const TextStyle(fontSize: 10.5, color: kMuted)),
          const SizedBox(height: 2),
          Text(
            d == null ? 'Select' : fmtDate(context.lang, d),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final ok = _free == true;
    final bad = _free == false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _dateBtn('Start date', _start, _pickStart),
            const SizedBox(width: 12),
            _dateBtn('End date', _end, _pickEnd),
          ],
        ),
        const SizedBox(height: 8),
        if (_checking)
          const Row(
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 8),
              Text('Checking availability…', style: TextStyle(fontSize: 12)),
            ],
          )
        else if (ok)
          const Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                size: 16,
                color: Color(0xFF16A34A),
              ),
              SizedBox(width: 6),
              Text(
                'Available for these dates',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF16A34A),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          )
        else if (bad)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.cancel_rounded, size: 16, color: Colors.red),
                  SizedBox(width: 6),
                  Text(
                    'Not available for these dates',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (_suggest != null)
                TextButton(
                  onPressed: () {
                    final len = _end!.difference(_start!).inDays;
                    setState(() {
                      _start = _suggest;
                      _end = _suggest!.add(Duration(days: len));
                    });
                    _afterChange();
                  },
                  child: Text(
                    'Use earliest free start: ${fmtDate(context.lang, _suggest!)}',
                  ),
                ),
            ],
          )
        else
          const Text(
            'Minimum stay is 1 month. Taken dates are greyed out.',
            style: TextStyle(fontSize: 11.5, color: kMuted),
          ),
        if (_msg != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _msg!,
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

// ====================================================================
// Shared little widgets
// ====================================================================
class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 18, 0, 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
    ),
  );
}

class _Dropdown extends StatelessWidget {
  final String value;
  final List<String> items;
  final ValueChanged<String> onChanged;
  const _Dropdown(this.value, this.items, this.onChanged);
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    // ignore: deprecated_member_use
    value: value,
    isExpanded: true,
    items: [for (final t in items) DropdownMenuItem(value: t, child: Text(t))],
    onChanged: (v) => onChanged(v ?? value),
    style: TextStyle(
      fontSize: 14,
      color: Theme.of(context).colorScheme.onSurface,
    ),
  );
}

class _Stepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _Stepper(this.value, this.onChanged);
  static const min = 1, max = 10;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        onPressed: value > min ? () => onChanged(value - 1) : null,
        icon: const Icon(Icons.remove_circle_outline_rounded),
      ),
      Text(
        '$value',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
      IconButton(
        onPressed: value < max ? () => onChanged(value + 1) : null,
        icon: const Icon(Icons.add_circle_outline_rounded),
      ),
    ],
  );
}

class _PropertyHeader extends StatelessWidget {
  final Property p;
  const _PropertyHeader(this.p);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: context.soft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 72,
          height: 72,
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
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: kSub,
              ),
              Text(p.city, style: const TextStyle(fontSize: 12, color: kMuted)),
              const SizedBox(height: 2),
              Text(
                '${money(p.price)} ${context.tr('per_month')}',
                style: TextStyle(
                  color: context.accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A price line with a flexible label (the _kv key column is too narrow).
Widget _priceRow(
  BuildContext context,
  String label,
  String value, {
  bool bold = false,
  bool info = false,
  Color? color,
}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    children: [
      Flexible(
        child: Text(
          label,
          style: TextStyle(
            fontSize: bold ? 13.5 : 12.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: color ?? (bold ? null : kMuted),
          ),
        ),
      ),
      if (info)
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _showTotalInfo(context),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: context.accent,
            ),
          ),
        ),
      const SizedBox(width: 8),
      const Spacer(),
      Text(
        value,
        style: TextStyle(
          fontSize: bold ? 14.5 : 12.5,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          color: color,
        ),
      ),
    ],
  ),
);

/// The (i) sign next to "Total to pay".
Future<void> _showTotalInfo(BuildContext context) => showDialog<void>(
  context: context,
  builder:
      (ctx) => AlertDialog(
        icon: Icon(Icons.info_outline_rounded, size: 34, color: ctx.accent),
        title: const Text(
          'Why is the total an estimate?',
          textAlign: TextAlign.center,
        ),
        content: const Text(
          'The total is the monthly rent multiplied by the number of months. '
          'The final amount can change depending on how you use the house, for '
          'example electricity and water bills or other charges agreed with the '
          'landlord. Utility bills are not included.\n\n'
          'That is why Rent now only charges the first month. The rest is settled '
          'later.',
          style: TextStyle(fontSize: 13, height: 1.5),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(110, 42)),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
);

String _pct(double rate) {
  final p = rate * 100;
  return p == p.roundToDouble() ? '${p.round()}%' : '${p.toStringAsFixed(1)}%';
}

// ====================================================================
// RENT NOW  (dates -> confirm pop-up -> Stripe -> success)
// ====================================================================
class RentPage extends StatefulWidget {
  final Property p;
  const RentPage(this.p, {super.key});
  @override
  State<RentPage> createState() => _RentPageState();
}

class _RentPageState extends State<RentPage> {
  final _note = TextEditingController();
  String _purpose = kPurposes.first;
  int _people = 1;
  StayValue _stay = const StayValue();
  bool _agree = false, _busy = false;
  double _sstRate = 0; // from the database; 0 = exempt (residential rent)

  @override
  void initState() {
    super.initState();
    RentalService.sstRate().then((r) {
      if (mounted) setState(() => _sstRate = r);
    });
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Quote? get _quote =>
      _stay.complete
          ? Quote.of(
            widget.p.price,
            _stay.start!,
            _stay.end!,
            sstRate: _sstRate,
          )
          : null;

  Future<void> _rent() async {
    final q = _quote;
    if (q == null) {
      _snack(context, 'Please choose your start and end dates.');
      return;
    }
    if (_stay.free != true) {
      _snack(
        context,
        'Those dates are not available. Please pick other dates.',
      );
      return;
    }
    if (!_agree) {
      _snack(context, 'Please accept the rental terms to continue.');
      return;
    }
    final lang = context.lang;
    final go = await confirmDialog(
      context,
      title: 'Confirm your rental',
      icon: Icons.home_work_outlined,
      confirm: 'Pay 1st month',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _kv('Property', widget.p.title),
          _kv('Check-in', fmtDate(lang, _stay.start!)),
          _kv('Check-out', fmtDate(lang, _stay.end!)),
          _kv(
            'Duration',
            '${q.days} days (${q.months} month${q.months > 1 ? 's' : ''} billed)',
          ),
          _kv('Purpose', _purpose),
          _kv('People', '$_people'),
          const Divider(height: 20),
          _priceRow(context, '1st month rent', money(q.firstMonthRent)),
          _priceRow(
            context,
            q.sstRate > 0 ? 'SST (${_pct(q.sstRate)})' : 'SST',
            q.sstRate > 0 ? money(q.firstMonthSst) : 'Exempt',
          ),
          _priceRow(
            context,
            'Pay now (1st month)',
            money(q.payNow),
            bold: true,
          ),
          const SizedBox(height: 4),
          _priceRow(
            context,
            'Total to pay (estimated)',
            money(q.total),
            info: true,
          ),
          const SizedBox(height: 8),
          const Text(
            "You'll pay the first month on Stripe's secure page. We hold these "
            'dates for you for 30 minutes while you pay. The rest depends on '
            'your usage (e.g. utility bills).',
            style: TextStyle(fontSize: 11.5, color: kMuted),
          ),
        ],
      ),
    );
    if (!go || !mounted) return;
    await _payFlow();
  }

  /// Rent now: the booking is created as PENDING and the customer goes straight
  /// to checkout to choose how to pay. Nothing is cancelled automatically: if a
  /// payment step fails the booking stays pending and can be retried.
  Future<void> _payFlow() async {
    setState(() => _busy = true);
    try {
      final h = await RentalService.createRental(
        propertyId: widget.p.id,
        start: _stay.start!,
        end: _stay.end!,
        purpose: _purpose,
        occupants: _people,
        note: _note.text,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder:
              (_) => CheckoutPage(
                hold: h,
                title: widget.p.title,
                period:
                    '${fmtDate(context.lang, _stay.start!)} to ${fmtDate(context.lang, _stay.end!)}',
              ),
        ),
      );
    } on AuthException catch (e) {
      if (mounted) _snack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _quote;
    return Scaffold(
      appBar: AppBar(title: const Text('Rent this place'), centerTitle: true),
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            _PropertyHeader(widget.p),
            const _Label('Rental period'),
            StayPicker(
              propertyId: widget.p.id,
              onChanged: (v) => setState(() => _stay = v),
            ),
            const _Label('Purpose of stay'),
            _Dropdown(_purpose, kPurposes, (v) => setState(() => _purpose = v)),
            const _Label('Number of people'),
            _Stepper(_people, (v) => setState(() => _people = v)),
            const _Label('Note to landlord (optional)'),
            UField(
              controller: _note,
              hint: 'e.g. arriving late, parking needed',
              maxLines: 3,
              maxLength: 300,
              validator: (v) => vLength(v, max: 300, what: 'Note'),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.soft,
                borderRadius: BorderRadius.circular(12),
              ),
              child:
                  q == null
                      ? const Text(
                        'Pick your dates to see the price.',
                        style: TextStyle(color: kMuted, fontSize: 12.5),
                      )
                      : Column(
                        children: [
                          _priceRow(
                            context,
                            'Monthly rent',
                            money(widget.p.price),
                          ),
                          _priceRow(
                            context,
                            'Duration',
                            '${q.days} days → ${q.months} month${q.months > 1 ? 's' : ''}',
                          ),
                          _priceRow(
                            context,
                            'Rent for ${q.months} month${q.months > 1 ? 's' : ''}',
                            money(q.rentTotal),
                          ),
                          _priceRow(
                            context,
                            q.sstRate > 0 ? 'SST (${_pct(q.sstRate)})' : 'SST',
                            q.sstRate > 0 ? money(q.sstTotal) : 'Exempt',
                          ),
                          if (q.sstRate <= 0)
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Residential rent is exempt from SST in Malaysia.',
                                style: TextStyle(fontSize: 11, color: kMuted),
                              ),
                            ),
                          const Divider(height: 18),
                          _priceRow(
                            context,
                            'Total to pay (estimated)',
                            money(q.total),
                            bold: true,
                            info: true,
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: context.accent.withAlpha(24),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              children: [
                                _priceRow(
                                  context,
                                  'Pay now (1st month${q.sstRate > 0 ? ' + SST' : ''})',
                                  money(q.payNow),
                                  bold: true,
                                  color: context.accent,
                                ),
                                if (q.months > 1)
                                  _priceRow(
                                    context,
                                    'Remaining (paid later)',
                                    money(q.remaining),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
            ),
            const SizedBox(height: 16),
            CheckLine(
              _agree,
              (v) => setState(() => _agree = v),
              'I agree to the rental terms and to pay the first month online now. '
              'I understand the final total may change with my utility usage.',
            ),
            const SizedBox(height: 18),
            BusyButton(
              busy: _busy,
              label:
                  q == null
                      ? 'Rent now'
                      : 'Rent now · ${money(q.payNow)} (1st month)',
              onPressed: _rent,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown while the customer pays on Stripe's page. Polls (and asks Stripe
/// directly) until the payment is recorded. Pops 'received' / 'paid' /
/// 'cancelled' / 'user'. [installmentId] = paying a later month.
class PaymentWaitDialog extends StatefulWidget {
  final RentalHold hold;
  final Uri url;
  final String? installmentId;
  final String? label;
  const PaymentWaitDialog(
    this.hold,
    this.url, {
    this.installmentId,
    this.label,
    super.key,
  });
  @override
  State<PaymentWaitDialog> createState() => _PaymentWaitDialogState();
}

class _PaymentWaitDialogState extends State<PaymentWaitDialog> {
  bool _stop = false;
  String _note = 'Complete the payment in the page that just opened.';

  @override
  void initState() {
    super.initState();
    RentalService.waitForPayment(
      widget.hold.bookingId,
      installmentId: widget.installmentId,
      cancelled: () => _stop,
    ).then((s) {
      if (_stop || !mounted) return;
      _stop = true;
      Navigator.pop(context, s);
    });
  }

  @override
  void dispose() {
    _stop = true;
    super.dispose();
  }

  Future<void> _check() async {
    try {
      await RentalService.verifyPayment(
        widget.hold.bookingId,
        installmentId: widget.installmentId,
      );
      final s = widget.installmentId != null
          ? await RentalService.installmentStatus(widget.installmentId!)
          : await RentalService.bookingStatus(widget.hold.bookingId);
      if (!mounted || _stop) return;
      if (s == 'paid' || s == 'received' || s == 'cancelled') {
        _stop = true;
        Navigator.pop(context, s);
      } else {
        setState(
          () => _note = 'Not paid yet. Finish paying, then check again.',
        );
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _note = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Waiting for payment', textAlign: TextAlign.center),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 4),
        const CircularProgressIndicator(),
        const SizedBox(height: 18),
        Text(
          '${widget.label == null ? '' : '${widget.label} · '}Reference ${widget.hold.reference} · ${money(widget.hold.amount)}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Text(
          _note,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: kMuted, height: 1.4),
        ),
      ],
    ),
    actionsAlignment: MainAxisAlignment.center,
    actionsOverflowAlignment: OverflowBarAlignment.center,
    actions: [
      TextButton(onPressed: _check, child: const Text("I've paid · check now")),
      TextButton(
        onPressed: () => RentalService.openCheckout(widget.url),
        child: const Text('Reopen payment page'),
      ),
      TextButton(
        onPressed: () {
          _stop = true;
          Navigator.pop(context, 'user');
        },
        child: const Text('Close'),
      ),
    ],
  );
}
