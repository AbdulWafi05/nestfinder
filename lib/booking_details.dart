import 'package:flutter/material.dart';

import 'profile_service.dart';
import 'rental_service.dart';
import 'skeleton.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';

const _green = Color(0xFF16A34A);
const _red = Color(0xFFDC2626);
const _amber = Color(0xFFD97706);
const _blue = Color(0xFF2563EB);

const _purple = Color(0xFF7C3AED);

/// What the customer / landlord should read for a booking.
///  Payment Pending      customer has not paid yet
///  Pending Reviewed     customer paid (online or directly), the LANDLORD has to approve
///  Pending Monthly Paid approved, but later months are still to be paid
///  Paid                 approved and every month is paid
String bookingStatusText(Booking b) => switch (b.stage) {
  'review' => 'Pending Reviewed',
  'monthly' => 'Pending Monthly Paid',
  'paid' => 'Paid',
  'cancelled' => 'Cancelled',
  _ => 'Payment Pending',
};

Color bookingStatusColor(Booking b) => switch (b.stage) {
  'review' => _blue,
  'monthly' => _purple,
  'paid' => _green,
  'cancelled' => _red,
  _ => _amber,
};

class BookingStatusChip extends StatelessWidget {
  final Booking b;
  const BookingStatusChip(this.b, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = bookingStatusColor(b);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withAlpha(30),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        bookingStatusText(b),
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared little pieces
// ---------------------------------------------------------------------------
class _Row extends StatelessWidget {
  final String label, value;
  const _Row(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12.5, color: kMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _section(String t) => Padding(
  padding: const EdgeInsets.only(top: 14, bottom: 2),
  child: Text(
    t.toUpperCase(),
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.6,
      color: kMuted,
    ),
  ),
);

Future<void> _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
  builder: (_) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: child,
    ),
  ),
);

// ---------------------------------------------------------------------------
// Booking details (customer: their own booking, landlord: a booking on their
// property, with the customer's contact details)
// ---------------------------------------------------------------------------
Future<void> showBookingDetails(
  BuildContext context,
  Booking b, {
  bool seller = false,
}) => _sheet(context, _BookingDetails(b, seller));

class _BookingDetails extends StatefulWidget {
  final Booking b;
  final bool seller;
  const _BookingDetails(this.b, this.seller);
  @override
  State<_BookingDetails> createState() => _BookingDetailsState();
}

class _BookingDetailsState extends State<_BookingDetails> {
  Map<String, dynamic>? _customer;
  bool _loadingCustomer = false;

  @override
  void initState() {
    super.initState();
    if (widget.seller) {
      _loadingCustomer = true;
      RentalService.bookingCustomer(widget.b.id).then((c) {
        if (mounted) {
          setState(() {
            _customer = c;
            _loadingCustomer = false;
          });
        }
      });
    }
  }

  String _d(DateTime? d) => d == null ? '' : context.date(d);

  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    final stay = b.endDate == null
        ? 'From ${_d(b.startDate)}'
        : '${_d(b.startDate)}  →  ${_d(b.endDate)}';
    final cust = _customer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(b.title, style: kSub)),
            const SizedBox(width: 8),
            BookingStatusChip(b),
          ],
        ),
        const SizedBox(height: 2),
        Text(b.city, style: const TextStyle(fontSize: 12.5, color: kMuted)),
        if (b.underReview)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _blue.withAlpha(20),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              b.paidOnline
                  ? (widget.seller
                      ? 'The customer paid online. Approve the booking to confirm it, or reject it to refund them.'
                      : 'You paid online. The landlord will review your booking and confirm it.')
                  : (widget.seller
                      ? 'The customer says they will pay you directly. Approve once you have received the money.'
                      : 'You chose to pay the landlord directly. The landlord will confirm once they receive your payment.'),
              style: const TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
        if (widget.seller) ...[
          _section('Customer'),
          if (_loadingCustomer)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Shimmer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Bone(width: 140, height: 12),
                    SizedBox(height: 10),
                    Bone(width: 200, height: 12),
                    SizedBox(height: 10),
                    Bone(width: 110, height: 12),
                  ],
                ),
              ),
            )
          else if (cust == null)
            const _Row('Details', 'Not available')
          else ...[
            _Row('Name', '${cust['name'] ?? ''}'),
            _Row('Email', '${cust['email'] ?? ''}'),
            _Row('Phone', '${cust['phone'] ?? ''}'),
          ],
        ],
        _section('Booking'),
        _Row('Reference', b.reference),
        _Row('Requested on', _d(b.createdAt)),
        _Row('Stay', stay),
        _Row('Length', '${b.months} month${b.months == 1 ? '' : 's'}'),
        _Row('Purpose', b.purpose),
        _Row('Occupants', b.occupants == null ? '' : '${b.occupants}'),
        _Row('Message', b.note),
        _section('Payment'),
        _Row('Amount', money(b.amount)),
        if ((b.sstAmount ?? 0) > 0) _Row('Includes SST', money(b.sstAmount!)),
        _Row(
          'Method',
          b.paymentMethod == null
              ? ''
              : (b.paymentMethod == 'stripe'
                  ? (b.paidOnline || b.status == 'paid' ? 'Paid online' : 'Online (not paid yet)')
                  : 'Pay landlord directly'),
        ),
        _Row('Paid on', _d(b.paymentReceivedAt ?? b.paidAt)),
        if (b.installments.isNotEmpty) ...[
          _section('Monthly payments'),
          _Row('Month 1', 'Paid when booking'),
          for (final i in b.installments)
            _Row(
              'Month ${i.monthNo}',
              i.paid
                  ? 'Paid on ${_d(i.paidAt)} · ${money(i.amount)}'
                  : (i.isOpen
                      ? 'Due now · ${money(i.amount)}'
                      : 'Opens ${_d(i.dueDate)} · ${money(i.amount)}'),
            ),
        ],
        if (b.refundStatus == 'refunded') const _Row('Refund', 'Refunded'),
        if (b.status == 'cancelled') ...[
          _section('Cancellation'),
          _Row(
            'Cancelled by',
            switch (b.cancelledBy) {
              'landlord' => 'Landlord',
              'customer' || 'user' => 'Customer',
              _ => '',
            },
          ),
          _Row('Reason', b.cancelReason),
        ],
      ],
    );
  }
}
