import 'package:flutter/material.dart';
import 'auth_pages.dart';
import 'auth_service.dart';
import 'theme.dart';

void toast(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

/// RBAC entry point: after login the user's role decides which home they see.
void goHome(BuildContext context, AppUser u) => Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => RoleHome(u),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      ),
      (_) => false,
    );

class RoleHome extends StatelessWidget {
  final AppUser user;
  const RoleHome(this.user, {super.key});

  (IconData, Color, List<String>) get _cfg => switch (user.role) {
        Role.customer => (Icons.person_search_rounded, kPrimary, ['Search and filter rentals', 'Request viewings and book', 'Find compatible housemates']),
        Role.landlord => (Icons.key_rounded, kAccent, ['Add and manage listings', 'Handle viewing and booking requests', 'See tenant enquiries']),
        Role.admin => (Icons.admin_panel_settings_rounded, const Color(0xFF00B894), ['Verify landlords', 'Remove fake listings', 'Manage all users']),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, color, perms) = _cfg;
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(24, 70, 24, 36),
          decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40))),
          child: FadeSlide(
            child: Column(children: [
              CircleAvatar(radius: 38, backgroundColor: Colors.white, child: Icon(icon, size: 40, color: color)),
              const SizedBox(height: 14),
              Text('Hi, ${user.username}', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
              Text(user.email, style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 12),
              Chip(label: Text('${user.role.label} account'), avatar: Icon(Icons.verified_user_rounded, size: 18, color: color)),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('What you can do', style: kSub),
            const SizedBox(height: 12),
            for (var n = 0; n < perms.length; n++)
              FadeSlide(
                index: n + 1,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: kShadow),
                  child: Row(children: [
                    Icon(Icons.check_circle_rounded, color: color),
                    const SizedBox(width: 12),
                    Expanded(child: Text(perms[n], style: const TextStyle(fontWeight: FontWeight.w600))),
                  ]),
                ),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginPage()), (_) => false),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Log out'),
            ),
          ]),
        ),
      ]),
    );
  }
}
