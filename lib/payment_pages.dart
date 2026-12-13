import 'package:flutter/material.dart';

import 'auth_service.dart' show AuthException;
import 'config.dart';
import 'home_pages.dart' show toast;
import 'payment_service.dart';
import 'rental_flow.dart' show confirmDialog;
import 'skeleton.dart';
import 'theme.dart';
import 'ui_bits.dart';

IconData _brandIcon(String b) => switch (b) {
  'visa' || 'mastercard' || 'amex' => Icons.credit_card_rounded,
  _ => Icons.credit_card_outlined,
};

// ===========================================================================
// Settings -> Payment methods
// ===========================================================================
class PaymentSettingsPage extends StatefulWidget {
  const PaymentSettingsPage({super.key});
  @override
  State<PaymentSettingsPage> createState() => _PaymentSettingsPageState();
}

class _PaymentSettingsPageState extends State<PaymentSettingsPage> {
  List<SavedCard> _cards = [];
  PaymentPrefs _prefs = const PaymentPrefs();
  bool _loading = true, _cardsFailed = false, _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await PaymentService.loadPrefs();
      if (mounted) setState(() => _prefs = prefs);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    await _loadCards();
    if (mounted) setState(() => _loading = false);
  }

  /// Cards come from Stripe. If that service is down the rest of the page still works.
  Future<void> _loadCards() async {
    try {
      final c = await PaymentService.cards();
      if (mounted) {
        setState(() {
          _cards = c;
          _cardsFailed = false;
        });
      }
    } on AuthException {
      if (mounted) setState(() => _cardsFailed = true);
    }
  }

  Future<void> _save(PaymentPrefs next) async {
    final old = _prefs;
    setState(() => _prefs = next);
    try {
      await PaymentService.savePrefs(next);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _prefs = old);
      toast(context, e.message);
    }
  }

  Future<void> _add() async {
    setState(() => _busy = true);
    try {
      final done = await PaymentService.addCard();
      if (!mounted) return;
      if (done) {
        await _loadCards();
        if (mounted) toast(context, 'Done. Pull down to refresh if your card is not listed yet.');
      }
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(SavedCard c) async {
    final ok = await confirmDialog(
      context,
      title: 'Remove this card?',
      icon: Icons.delete_outline_rounded,
      confirm: 'Remove',
      body: Text(
        '${c.brandLabel} •••• ${c.last4} will be removed from your account.',
        textAlign: TextAlign.center,
      ),
    );
    if (!ok || !mounted) return;
    try {
      await PaymentService.removeCard(c.id);
      if (_prefs.defaultCardId == c.id) {
        await _save(_prefs.copyWith(clearDefault: true));
      }
      await _loadCards();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  // ---------------- pieces ----------------
  Widget _cardTile(SavedCard c) {
    final isDefault = _prefs.defaultCardId == c.id ||
        (_prefs.defaultCardId == null && _cards.first.id == c.id);
    return ListTile(
      leading: Icon(_brandIcon(c.brand), color: context.accent, size: 28),
      title: Text(
        '${c.brandLabel} •••• ${c.last4}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        c.expired ? 'Expired ${c.expiry}' : 'Expires ${c.expiry}',
        style: TextStyle(color: c.expired ? Colors.red : kMuted, fontSize: 12),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isDefault)
            Chip(
              visualDensity: VisualDensity.compact,
              label: const Text('Default', style: TextStyle(fontSize: 11)),
              backgroundColor: kPrimary.withAlpha(25),
              side: BorderSide.none,
            ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'default') _save(_prefs.copyWith(defaultCardId: c.id));
              if (v == 'remove') _remove(c);
            },
            itemBuilder: (_) => [
              if (!isDefault)
                const PopupMenuItem(value: 'default', child: Text('Make default')),
              const PopupMenuItem(value: 'remove', child: Text('Remove')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _method(
    PayMethod m,
    IconData icon,
    String title,
    String sub, {
    bool enabled = true,
    Widget? extra,
  }) {
    final selected = _prefs.method == m;
    return Column(
      children: [
        ListTile(
          enabled: enabled,
          leading: Icon(icon, color: enabled ? context.accent : kMuted),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          subtitle: Text(sub, style: const TextStyle(fontSize: 12)),
          trailing: Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? context.accent : kMuted,
          ),
          onTap: enabled ? () => _save(_prefs.copyWith(method: m)) : null,
        ),
        if (selected && extra != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(72, 0, 16, 12),
            child: extra,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payment methods')),
    body: PageBody(
      child: _loading
          ? const SkeletonList(count: 4)
          : _error != null
          ? ErrorState(_error!, () {
              setState(() {
                _loading = true;
                _error = null;
              });
              _load();
            })
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                children: [
                  const SectionLabel('SAVED CARDS'),
                  MenuGroup(
                    children: [
                      if (_cardsFailed)
                        ListTile(
                          leading: const Icon(Icons.cloud_off_rounded, color: kMuted),
                          title: const Text('Could not load your cards'),
                          trailing: TextButton(
                            onPressed: _loadCards,
                            child: const Text('Retry'),
                          ),
                        )
                      else if (_cards.isEmpty)
                        const ListTile(
                          leading: Icon(Icons.credit_card_off_outlined, color: kMuted),
                          title: Text('No saved cards'),
                          subtitle: Text('Save one to pay faster next time'),
                        )
                      else
                        for (final c in _cards) _cardTile(c),
                      ListTile(
                        leading: _busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              )
                            : Icon(Icons.add_card_rounded, color: context.accent),
                        title: Text(
                          'Add debit / credit card',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: context.accent,
                          ),
                        ),
                        onTap: _busy ? null : _add,
                      ),
                    ],
                  ),
                  const SectionLabel('HOW I PREFER TO PAY'),
                  MenuGroup(
                    children: [
                      _method(
                        PayMethod.card,
                        Icons.credit_card_rounded,
                        'Debit / credit card',
                        'Visa, Mastercard, American Express',
                      ),
                      _method(
                        PayMethod.fpx,
                        Icons.account_balance_rounded,
                        'Online banking (FPX)',
                        'Pay from your Malaysian bank account',
                        extra: DropdownButtonFormField<String>(
                          // ignore: deprecated_member_use
                          value: kFpxBanks.containsKey(_prefs.fpxBank)
                              ? _prefs.fpxBank
                              : null,
                          isExpanded: true,
                          hint: const Text('Choose your bank'),
                          items: [
                            for (final e in kFpxBanks.entries)
                              DropdownMenuItem(value: e.key, child: Text(e.value)),
                          ],
                          onChanged: (v) {
                            if (v != null) _save(_prefs.copyWith(fpxBank: v));
                          },
                        ),
                      ),
                      _method(
                        PayMethod.grabpay,
                        Icons.qr_code_2_rounded,
                        'GrabPay (e-wallet / QR)',
                        'Scan or approve in your Grab app',
                      ),
                      _method(
                        PayMethod.tng,
                        Icons.qr_code_scanner_rounded,
                        "Touch 'n Go eWallet",
                        kTngEnabled
                            ? 'Pay with your TNG eWallet QR'
                            : 'Not available yet (our payment provider does not support it)',
                        enabled: kTngEnabled,
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 14, 4, 0),
                    child: Text(
                      'Cards are stored securely by Stripe; NestFinder never sees '
                      'your card number. Online banking and e-wallet payments are '
                      'one-time, so we only remember which one you like and '
                      'pre-select it when you pay.',
                      style: TextStyle(fontSize: 11.5, color: kMuted, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
    ),
  );
}
