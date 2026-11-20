import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'auth_pages.dart';
import 'auth_service.dart' show AuthException;
import 'dialogs.dart';
import 'home_pages.dart' show toast;
import 'landlord_service.dart';
import 'motion.dart';
import 'theme.dart';
import 'validators.dart';

// ---------------- Landlord application form ----------------
class LandlordApplyPage extends StatefulWidget {
  const LandlordApplyPage({super.key});
  @override
  State<LandlordApplyPage> createState() => _LandlordApplyPageState();
}

class _LandlordApplyPageState extends State<LandlordApplyPage> {
  static const _types = ['Individual owner', 'Company', 'Property agency'];

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _reg = TextEditingController();
  final _contact = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();
  String _type = _types.first;
  final List<PlatformFile> _files = [];
  final _shake = GlobalKey<ShakeState>();
  bool _confirm = false, _busy = false, _dirty = false;

  @override
  void dispose() {
    for (final c in [_name, _reg, _contact, _phone, _email, _address, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _req(String? v) => vRequired(v);

  Future<void> _pick() async {
    final res = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true, // bytes are needed for upload (also works on web)
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (res == null || !mounted) return;
    for (final f in res.files) {
      if (f.size == 0) {
        toast(context, '${f.name} is empty');
      } else if (_files.any((x) => x.name == f.name && x.size == f.size)) {
        toast(context, '${f.name} is already added');
      } else if (f.size > kMaxDocBytes) {
        toast(context, '${f.name} is larger than 5 MB');
      } else if (_files.length >= 5) {
        toast(context, 'You can upload up to 5 files');
        break;
      } else {
        _files.add(f);
      }
    }
    setState(() => _dirty = true);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) {
      _shake.currentState?.shake();
      toast(context, 'Please fix the highlighted fields');
      return;
    }
    if (_files.isEmpty) {
      _shake.currentState?.shake();
      toast(context, 'Please upload at least one supporting document');
      return;
    }
    if (!_confirm) {
      _shake.currentState?.shake();
      toast(context, 'Please confirm that the information is correct');
      return;
    }
    // Last look before sending: the email must be right, it is the login.
    final go = await confirmDialog(
      context,
      title: 'Submit your application?',
      icon: Icons.assignment_turned_in_outlined,
      confirm: 'Submit',
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SummaryRow('Business', clean(_name.text)),
          SummaryRow('Type', _type),
          SummaryRow('Contact', clean(_contact.text)),
          SummaryRow('Phone', clean(_phone.text)),
          SummaryRow('Email', clean(_email.text), bold: true),
          SummaryRow('Documents', '${_files.length} file(s)'),
          const SizedBox(height: 8),
          const Text(
            'You cannot edit this after sending. Make sure the email is the one you will log in with.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: kMuted, height: 1.4),
          ),
        ],
      ),
    );
    if (!go || !mounted) return;
    setState(() => _busy = true);
    try {
      await submitLandlordApplication(
        businessName: clean(_name.text),
        businessType: _type,
        registrationNo: clean(_reg.text),
        contactName: clean(_contact.text),
        phone: clean(_phone.text),
        email: clean(_email.text),
        address: clean(_address.text),
        description: clean(_notes.text),
        files: _files,
      );
      if (!mounted) return;
      _dirty = false;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ApplicationSubmittedPage(_email.text.trim()),
        ),
      );
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } catch (_) {
      if (mounted) toast(context, 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => UnsavedGuard(
    dirty: _dirty && !_busy,
    child: AuthShell(
    title: 'Become a Landlord',
    subtitle: 'Tell us about your business. Our team will verify\nthe details before your account is upgraded.',
    back: true,
    child: Form(
      key: _form,
      onChanged: () {
        if (!_dirty) setState(() => _dirty = true);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            // ignore: deprecated_member_use
            value: _type,
            items: [
              for (final t in _types) DropdownMenuItem(value: t, child: Text(t)),
            ],
            onChanged: (v) => setState(() => _type = v ?? _type),
            style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(height: 6),
          UField(
            controller: _name,
            hint: 'Business / owner name',
            maxLength: 80,
            capitalization: TextCapitalization.words,
            validator: (v) => vName(v, what: 'Name'),
          ),
          const SizedBox(height: 6),
          UField(
            controller: _reg,
            hint: 'Registration no. (e.g. SSM) or ID no.',
            maxLength: 30,
            validator: (v) => vRegNo(v),
          ),
          const SizedBox(height: 6),
          UField(
            controller: _contact,
            hint: 'Contact person',
            maxLength: 80,
            capitalization: TextCapitalization.words,
            validator: (v) => vName(v, what: 'Contact name'),
          ),
          const SizedBox(height: 6),
          UField(
            controller: _phone,
            hint: 'Phone number',
            type: TextInputType.phone,
            maxLength: 20,
            validator: (v) => vPhone(v),
          ),
          const SizedBox(height: 6),
          UField(
            controller: _email,
            hint: 'Email (use the one you will log in with)',
            type: TextInputType.emailAddress,
            maxLength: 254,
            validator: vEmail,
          ),
          const SizedBox(height: 6),
          UField(
            controller: _address,
            hint: 'Business address',
            maxLines: 2,
            maxLength: 200,
            validator: (v) => vLength(v, min: 8, max: 200, what: 'Address'),
          ),
          const SizedBox(height: 6),
          UField(
            controller: _notes,
            hint: 'About your properties (optional)',
            maxLines: 3,
            maxLength: 500,
            validator: (v) => vLength(v, max: 500, what: 'Notes'),
          ),
          const SizedBox(height: 20),
          const Text(
            'Supporting documents',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Business registration, ID, proof of ownership.\nPDF, JPG or PNG, max 5 MB each, up to 5 files.',
            style: TextStyle(fontSize: 11.5, color: kMuted),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.upload_file_rounded, size: 20),
            label: const Text('Upload documents'),
          ),
          for (var i = 0; i < _files.length; i++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.insert_drive_file_outlined, color: kPrimary),
              title: Text(
                _files[i].name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text('${(_files[i].size / 1024).round()} KB'),
              trailing: IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => setState(() => _files.removeAt(i)),
              ),
            ),
          const SizedBox(height: 16),
          CheckLine(
            _confirm,
            (v) => setState(() => _confirm = v),
            'I confirm the information and documents are correct',
          ),
          const SizedBox(height: 18),
          Shake(
            key: _shake,
            child: BusyButton(busy: _busy, label: 'Submit request', onPressed: _submit),
          ),
        ],
      ),
    ),
    ),
  );
}

// ---------------- Request received ----------------
class ApplicationSubmittedPage extends StatelessWidget {
  final String email;
  const ApplicationSubmittedPage(this.email, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: FadeSlide(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: kPrimary.withAlpha(24),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.hourglass_top_rounded,
                      size: 44,
                      color: kPrimary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Your request is being processed',
                    textAlign: TextAlign.center,
                    style: kHead,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Thanks! We're reviewing your business details. We'll send an email to $email with further updates.\n\nOnce approved, log in with that email to open your landlord dashboard.",
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, height: 1.45),
                  ),
                  const SizedBox(height: 28),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const LoginPage()),
                      (_) => false,
                    ),
                    child: const Text('Back to login'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
