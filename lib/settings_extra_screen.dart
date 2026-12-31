import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_screen.dart';
import 'profile_screen.dart';

class SettingsExtraSection extends StatefulWidget {
  final String fullName;
  final String contact;
  final bool isVerified;
  final bool profileLocked;
  final String privacy;
  final String language;
  final VoidCallback onRefreshParent;

  const SettingsExtraSection({
    super.key,
    required this.fullName,
    required this.contact,
    required this.isVerified,
    required this.profileLocked,
    required this.privacy,
    required this.language,
    required this.onRefreshParent,
  });

  @override
  State<SettingsExtraSection> createState() => _SettingsExtraSectionState();
}

class _SettingsExtraSectionState extends State<SettingsExtraSection> {
  static const Color fbBlue = Color(0xFF1877F2);
  static const Color fbBg = Color(0xFFF0F2F5);
  static const Color fbWhite = Color(0xFFFFFFFF);
  static const Color fbText = Color(0xFF050505);

  late bool _isVerified;
  late bool _profileLocked;
  late String _privacy;
  late String _language;

  @override
  void initState() {
    super.initState();
    _isVerified = widget.isVerified;
    _profileLocked = widget.profileLocked;
    _privacy = widget.privacy;
    _language = widget.language;
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? Colors.red.shade700 : fbBlue,
      ),
    );
  }

  Future<void> _toggleProfileLock(bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('nb_profile_locked', val);
    setState(() => _profileLocked = val);
    widget.onRefreshParent();
    _snack(val ? 'Profile Locked' : 'Profile Unlocked');
  }

    void _openVerifiedSheet() {
    int selectedDays = 30;
    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.verified_rounded, color: fbBlue, size: 48),
              const SizedBox(height: 8),
              const Text(
                'NB Tok Verified (Blue Tick)',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                _isVerified
                    ? 'Your Blue Tick badge is currently ACTIVE.'
                    : 'Choose a plan. Badge auto-expires at plan end with renewal alert.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
              const SizedBox(height: 14),
              ...[
                {'days': 30, 'label': '1 Month (30 Days)', 'price': '\$4.99'},
                {'days': 90, 'label': '3 Months (90 Days)', 'price': '\$12.99'},
                {'days': 365, 'label': '1 Year (365 Days)', 'price': '\$44.99'},
              ].map((plan) {
                final int d = plan['days'] as int;
                final bool sel = selectedDays == d;
                return GestureDetector(
                  onTap: () => setSheet(() => selectedDays = d),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: sel ? const Color(0xFFE7F3FF) : fbBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: sel ? fbBlue : Colors.transparent, width: 1.5),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(plan['label'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(plan['price'].toString(), style: const TextStyle(fontWeight: FontWeight.w800, color: fbBlue)),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: fbBlue,
                    foregroundColor: fbWhite,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    final prefs = await SharedPreferences.getInstance();
                    final expiry = DateTime.now().add(Duration(days: selectedDays));
                    await prefs.setBool('nb_is_verified', true);
                    await prefs.setString('nb_verified_until', expiry.toIso8601String());
                    await prefs.setBool('nb_verified_expired_notified', false);
                    setState(() => _isVerified = true);
                    widget.onRefreshParent();
                    if (ctx.mounted) Navigator.pop(ctx);
                    _snack('Success! Blue Tick activated for $selectedDays days.');
                  },
                  child: Text(
                    _isVerified ? 'Extend / Renew Plan' : 'Activate Blue Tick',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  void _openChangePasswordSheet() {
    final passCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Change Password',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: InputDecoration(
                hintText: 'Enter new password (min 6 chars)',
                filled: true,
                fillColor: fbBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: fbBlue,
                  foregroundColor: fbWhite,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () async {
                  final newPass = passCtrl.text.trim();
                  if (newPass.length < 6) {
                    _snack('Password must be at least 6 characters', error: true);
                    return;
                  }
                  try {
                    await Supabase.instance.client.auth.updateUser(
                      UserAttributes(password: newPass),
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    _snack('Password updated successfully!');
                  } catch (e) {
                    _snack('Could not update password', error: true);
                  }
                },
                child: const Text('Update Password', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }
  void _openPrivacySheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Default Post Privacy',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            ...['Public', 'Friends', 'Only Me'].map((opt) {
              return ListTile(
                leading: Icon(
                  opt == 'Public'
                      ? Icons.public_rounded
                      : (opt == 'Friends'
                          ? Icons.group_rounded
                          : Icons.lock_rounded),
                  color: fbBlue,
                ),
                title: Text(opt, style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: _privacy == opt
                    ? const Icon(Icons.check_circle_rounded, color: fbBlue)
                    : null,
                onTap: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('nb_post_privacy', opt);
                  setState(() => _privacy = opt);
                  widget.onRefreshParent();
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack('Post privacy set to $opt');
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _openLanguageSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'App Language',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            ...['English', 'Nepali', 'Arabic', 'Hindi'].map((lang) {
              return ListTile(
                title: Text(lang, style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: _language == lang
                    ? const Icon(Icons.check_circle_rounded, color: fbBlue)
                    : null,
                onTap: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('nb_language', lang);
                  setState(() => _language = lang);
                  widget.onRefreshParent();
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack('Language changed to $lang');
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _logout() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (_) => false,
    );
  }

  Widget _item(IconData icon, Color c, String title, String sub, VoidCallback onTap) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: c.withOpacity(0.12),
        child: Icon(icon, color: c),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: fbText)),
      subtitle: Text(sub, style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 24, thickness: 6, color: fbBg),
        _item(
          Icons.verified_rounded,
          fbBlue,
          'NB Tok Verified (Blue Tick)',
          _isVerified ? 'Verified Account Active' : 'Get official Blue Tick badge',
          _openVerifiedSheet,
        ),
        _item(
          Icons.person_rounded,
          Colors.indigo,
          'Account & Profile',
          '${widget.fullName} • ${widget.contact}',
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ProfileScreen()),
          ),
        ),
        _item(
          Icons.lock_reset_rounded,
          Colors.deepPurple,
          'Change Password',
          'Update your account security password',
          _openChangePasswordSheet,
        ),
        SwitchListTile(
          secondary: CircleAvatar(
            backgroundColor: Colors.teal.withOpacity(0.12),
            child: const Icon(Icons.lock_person_rounded, color: Colors.teal),
          ),
          title: const Text('Lock Profile', style: TextStyle(fontWeight: FontWeight.w700, color: fbText)),
          subtitle: Text(
            _profileLocked ? 'Only friends see full profile' : 'Public profile visible to everyone',
            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
          ),
          value: _profileLocked,
          activeColor: fbBlue,
          onChanged: _toggleProfileLock,
        ),
        _item(
          Icons.public_rounded,
          Colors.deepOrange,
          'Post Audience & Privacy',
          'Default: $_privacy',
          _openPrivacySheet,
        ),
        _item(
          Icons.language_rounded,
          Colors.blueGrey,
          'App Language',
          _language,
          _openLanguageSheet,
        ),
        _item(
          Icons.policy_rounded,
          Colors.brown,
          'Community Standards & Policies',
          'Monetization, 18+ safety & terms',
          () => _snack('NB Tok Global follows strict 18+ & anti-spam rules.'),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
                side: BorderSide(color: Colors.red.shade300),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _logout,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Log Out', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
