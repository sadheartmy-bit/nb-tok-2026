import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_screen.dart';
import 'followers_balance_screen.dart';
import 'wallet_screen.dart';
import 'settings_detail_screens.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  int _followersCount = 0;
  double _followersBalance = 0.0;
  bool _isProMode = false;

  @override
  void initState() {
    super.initState();
    _loadSettingsData();
  }

  Future<void> _loadSettingsData() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final data = await _supabase
          .from('profiles')
          .select('followers_count, followers_balance, is_pro_mode')
          .eq('id', user.id)
          .maybeSingle();

      if (data != null && mounted) {
        final count = (data['followers_count'] ?? 0) as int;
        final bal = ((data['followers_balance'] ?? 0) as num).toDouble();
        final pro = (data['is_pro_mode'] ?? false) as bool;

        setState(() {
          _followersCount = count;
          _followersBalance = bal;
          _isProMode = count >= 20 ? pro : false;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleProMode(bool value) async {
    if (_followersCount < 20) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Professional Mode unlocks at 20 followers (${20 - _followersCount} more needed)',
          ),
        ),
      );
      return;
    }
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    setState(() => _isProMode = value);
    try {
      await _supabase
          .from('profiles')
          .update({'is_pro_mode': value}).eq('id', user.id);
    } catch (_) {}
  }

  Future<void> _logout() async {
    await _supabase.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'Settings & Privacy',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1877F2)))
          : RefreshIndicator(
              onRefresh: _loadSettingsData,
              color: const Color(0xFF1877F2),
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  _sectionTitle('Creator & Earnings'),
                  _card([
                    _navTile(
                      Icons.people_alt_outlined,
                      const Color(0xFF1877F2),
                      'Followers Balance',
                      '$_followersCount followers • \$${_followersBalance.toStringAsFixed(3)}',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const FollowersBalanceScreen()),
                      ).then((_) => _loadSettingsData()),
                    ),
                    const Divider(height: 1),
                    _navTile(
                      Icons.account_balance_wallet_outlined,
                      Colors.green,
                      'Creator Wallet',
                      'Manage USD earnings, diamonds & payouts',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const CreatorWalletScreen()),
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      activeColor: const Color(0xFF1877F2),
                      secondary: Icon(
                        _followersCount >= 20 ? Icons.verified : Icons.lock_outline,
                        color: _followersCount >= 20 ? const Color(0xFF1877F2) : Colors.grey,
                      ),
                      title: const Text('Professional Mode', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        _followersCount >= 20
                            ? 'Unlocked! Access creator tools & insights'
                            : 'Unlocks automatically at 20 followers ($_followersCount/20)',
                      ),
                      value: _isProMode,
                      onChanged: _toggleProMode,
                    ),
                  ]),
                  const SizedBox(height: 14),
                  _sectionTitle('Account & Security'),
                  _card([
                    _navTile(
                      Icons.person_outline,
                      const Color(0xFF1877F2),
                      'Personal Information',
                      'Edit name, username, bio & website',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PersonalInfoScreen()),
                      ).then((_) => _loadSettingsData()),
                    ),
                    const Divider(height: 1),
                    _navTile(
                      Icons.lock_outline,
                      Colors.indigo,
                      'Password & Security',
                      'Change password & login protection',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PasswordSecurityScreen()),
                      ),
                    ),
                    const Divider(height: 1),
                    _navTile(
                      Icons.shield_outlined,
                      Colors.teal,
                      'Privacy & Blocked Users',
                      'Manage private account & unblock users',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PrivacyBlockedScreen()),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  _sectionTitle('Preferences & Support'),
                  _card([
                    _navTile(
                      Icons.language,
                      Colors.orange,
                      'Language & Region',
                      'App language & content region',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const LanguageRegionScreen()),
                      ),
                    ),
                    const Divider(height: 1),
                    _navTile(
                      Icons.notifications_none,
                      Colors.purple,
                      'Notifications & Data Saver',
                      'Push alerts & video data usage',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const NotificationsDataScreen()),
                      ),
                    ),
                    const Divider(height: 1),
                    _navTile(
                      Icons.help_outline,
                      Colors.blueGrey,
                      'Help Center & Report',
                      'FAQs & send feedback to NB Tok',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const HelpCenterScreen()),
                      ),
                    ),
                    const Divider(height: 1),
                    _navTile(
                      Icons.delete_forever_outlined,
                      Colors.red,
                      'Delete Account',
                      'Permanently remove your profile & data',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const DeleteAccountScreen()),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.red,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: const BorderSide(color: Colors.redAccent),
                      ),
                    ),
                    onPressed: _logout,
                    icon: const Icon(Icons.logout),
                    label: const Text('Log Out', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Text(
          title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black54),
        ),
      );

  Widget _card(List<Widget> children) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Column(children: children),
      );

  Widget _navTile(IconData icon, Color color, String title, String subtitle, VoidCallback onTap) =>
      ListTile(
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        trailing: const Icon(Icons.chevron_right, color: Colors.black45),
        onTap: onTap,
      );
}
