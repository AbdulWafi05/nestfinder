import 'package:flutter/material.dart';

import 'auth_pages.dart' show BusyButton;
import 'auth_service.dart' show AuthException;
import 'dialogs.dart';
import 'home_pages.dart' show toast;
import 'rental_flow.dart' show PaymentWaitDialog;
import 'rental_service.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';

/// Checkout for a PENDING booking: the customer chooses how to pay.
///
///  * Pay online (Stripe: cards, FPX, e-wallets): opens Stripe's page.
///  * Pay the landlord directly (cash / bank transfer): the booking stays
///    pending until the landlord taps "Mark as paid".
///
/// Nothing here cancels the booking by itself. If a step fails, the error is
/// shown and the customer can try again, choose the other method, or cancel.
class CheckoutPage extends StatefulWidget {
  final RentalHold hold;
  final String title, period;
  const CheckoutPage({
    super.key,
    required this.hold,
    required this.title,
    this.period = '',
  });

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  String _method = 'stripe'; // 'stripe' | 'offline'
  bool _busy = false;
  String? _error;

  Future<void> _continue() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_method == 'offline') {
        await RentalService.setPaymentMethod(widget.hold.bookingId, 'offline');
        if (!mounted) return;
        await successDialog(
          context,
          title: 'Booking sent to the landlord',
          message:
              'Reference ${widget.hold.reference}. Pay ${money(widget.hold.amount)} '
              'to the landlord directly. Your booking shows "Pending Reviewed" until '
              'the landlord confirms your payment. We will notify you.',
          button: 'Back to home',
        );
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
        return;
      }

      // ---- online payment ----
      try {
        await RentalService.setPaymentMethod(widget.hold.bookingId, 'stripe');
      } on AuthException {
        // older database without the function: the checkout below still works
      }
      final url = await RentalService.checkoutUrl(widget.hold.bookingId);
      final opened = await RentalService.openCheckout(url);
      if (!opened) throw const AuthException('Could not open the payment page.');
      if (!mounted) return;
      setState(() => _busy = false);
      final result = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PaymentWaitDialog(widget.hold, url),
      );
      if (!mounted) return;
      if (result == 'received' || result == 'paid') {
        await successDialog(
          context,
          title: 'Payment received!',
          message:
              'Your reference is ${widget.hold.reference}. The landlord was told '
              'and will review your booking. It shows "Pending Reviewed" in your '
              'transaction history until the landlord approves it.',
          button: 'Back to home',
        );
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      } else if (result == 'cancelled') {
        setState(() => _error = 'This booking was cancelled. You can start a new one.');
      } else {
        toast(
          context,
          'Payment not confirmed yet. Your booking is still pending: pay from '
          'your transaction history, or it is released when the hold ends.',
        );
      }
    } on AuthException catch (e) {
      // The booking is NOT cancelled: show why and let the customer retry.
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final ok = await confirmDialog(
      context,
      title: 'Cancel this booking?',
      icon: Icons.cancel_outlined,
      confirm: 'Cancel booking',
      danger: true,
      body: Text(
        'Booking ${widget.hold.reference} will be cancelled and the dates released.',
        textAlign: TextAlign.center,
      ),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await RentalService.cancelRental(widget.hold.bookingId);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _option(String id, IconData icon, String title, String body) {
    final selected = _method == id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: context.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? context.accent : context.line,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: InkWell(
          onTap: _busy ? null : () => setState(() => _method = id),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: context.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(body, style: const TextStyle(fontSize: 12.5, height: 1.4, color: kMuted)),
                    ],
                  ),
                ),
                Icon(
                  selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: selected ? context.accent : kMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Checkout'), centerTitle: true),
    body: PageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.soft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                if (widget.period.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(widget.period, style: const TextStyle(fontSize: 12.5, color: kMuted)),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text('Reference', style: TextStyle(color: kMuted, fontSize: 12.5)),
                    const Spacer(),
                    Text(widget.hold.reference, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Text('Status', style: TextStyle(color: kMuted, fontSize: 12.5)),
                    const Spacer(),
                    const Text(
                      'Pending payment',
                      style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFD97706)),
                    ),
                  ],
                ),
                const Divider(height: 22),
                Row(
                  children: [
                    const Text('Pay now (1st month)', style: TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    Text(
                      money(widget.hold.amount),
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: context.accent),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text('Choose how to pay', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 10),
          _option(
            'stripe',
            Icons.credit_card_rounded,
            'Pay online',
            'Card, online banking (FPX) or e-wallet on Stripe\'s secure page. '
                'Confirmed automatically.',
          ),
          _option(
            'offline',
            Icons.handshake_outlined,
            'Pay the landlord directly',
            'Cash or bank transfer. The booking stays pending until the landlord '
                'confirms they received it.',
          ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withAlpha(20),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline_rounded, color: Colors.red, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$_error\n\nYour booking is still pending. You can try again or choose another way to pay.',
                      style: const TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          BusyButton(
            busy: _busy,
            label: _method == 'stripe'
                ? 'Pay ${money(widget.hold.amount)} online'
                : 'Confirm, I will pay the landlord',
            onPressed: _continue,
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: _busy ? null : _cancel,
            child: const Text('Cancel booking', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    ),
  );
}
