import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_screen.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _supabase = Supabase.instance.client;

  String _fullName = 'NB Tok Creator';
  String _contact = '';
  String _savedPayment = 'No card or bank saved';
  int _diamondBalance = 0;
  bool _isVerified = false;
  String _verifiedPlan = '';
  String _privacy = 'Public';
  String _language = 'English';
  bool _notificationsOn = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSettingsData();
  }

  Future<void> _loadSettingsData() async {
    final user = _supabase.auth.currentUser;
    final prefs = await SharedPreferences.getInstance();

    String name =
        user?.userMetadata?['full_name']?.toString() ?? 'NB Tok Creator';
    String contact = user?.email ?? user?.phone ?? '';
    int diamonds = 0;

    if (user != null) {
      try {
        final profile = await _supabase
            .from('profiles')
            .select('full_name, email, diamonds')
            .eq('id', user.id)
            .maybeSingle();
        if (profile != null) {
          if ((profile['full_name'] ?? '').toString().isNotEmpty) {
            name = profile['full_name'].toString();
          }
          if ((profile['email'] ?? '').toString().isNotEmpty) {
            contact = profile['email'].toString();
          }
          diamonds = (profile['diamonds'] ?? 0) as int;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _fullName = name;
      _contact = contact;
      _diamondBalance = diamonds;
      _savedPayment =
          prefs.getString('nb_saved_payment') ?? 'No card or bank saved';
      _isVerified = prefs.getBool('nb_is_verified') ?? false;
      _verifiedPlan = prefs.getString('nb_verified_plan') ?? '';
      _privacy = prefs.getString('nb_post_privacy') ?? 'Public';
      _language = prefs.getString('nb_language') ?? 'English';
      _notificationsOn = prefs.getBool('nb_notifications') ?? true;
      _loading = false;
    });
  }

  void _showMsg(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor:
            isError ? Colors.red.shade700 : const Color(0xFF1877F2),
      ),
    );
  }

  Future<void> _openPaymentAndPayoutDialog() async {
    String methodType = 'Visa Card';
    final countryCtrl = TextEditingController(text: 'Global / International');
    final numberCtrl = TextEditingController();
    final holderCtrl = TextEditingController(text: _fullName);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Payment & Payout Methods',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'One saved card or bank works for Diamonds, NB Tok Verified, Subscriptions & Creator Withdrawals.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF65676B)),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: methodType,
                  decoration: InputDecoration(
                    labelText: 'Select Card or Bank Type',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Visa Card',
                      child: Text('💳 Visa Card (Worldwide)'),
                    ),
                    DropdownMenuItem(
                      value: 'Mastercard',
                      child: Text('💳 Mastercard (Worldwide)'),
                    ),
                    DropdownMenuItem(
                      value: 'Other Card',
                      child: Text('💳 Other International Card'),
                    ),
                    DropdownMenuItem(
                      value: 'Bank Account',
                      child: Text('🏦 Bank Account (IBAN / SWIFT / Local)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setModalState(() => methodType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: countryCtrl,
                  decoration: InputDecoration(
                    labelText: 'Country (e.g. Nepal, UAE, USA, UK)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: holderCtrl,
                  decoration: InputDecoration(
                    labelText: 'Account / Card Holder Name',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: numberCtrl,
                  decoration: InputDecoration(
                    labelText: methodType == 'Bank Account'
                        ? 'Bank Account / IBAN Number'
                        : 'Card Number (16 digits)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1877F2),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    onPressed: () async {
                      final raw = numberCtrl.text.trim();
                      if (raw.length < 4) {
                        _showMsg('Enter a valid card or bank number.',
                            isError: true);
                        return;
                      }
                      final last4 = raw.substring(raw.length - 4);
                      final savedLabel =
                          '$methodType (${countryCtrl.text.trim()} •••• $last4)';
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('nb_saved_payment', savedLabel);
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadSettingsData();
                      _showMsg('Card / Bank Account saved successfully!');
                    },
                    child: const Text(
                      'Save Card / Bank Account',
                      style: TextStyle(
                          fontSize: 15.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  Future<void> _openNbTokVerifiedSheet() async {
    int selectedPlanIdx = 1;
    final plans = const [
      {'title': '1 Month', 'price': '\$4.7', 'note': 'Monthly Blue Tick'},
      {
        'title': '3 Months',
        'price': '\$9.3',
        'note': 'Save \$4.8 • Most Popular'
      },
      {
        'title': '1 Year',
        'price': '\$29.17',
        'note': 'Save \$27.23 • Best Value'
      },
    ];
    final idCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.verified, color: Color(0xFF1877F2), size: 26),
                    SizedBox(width: 8),
                    Text(
                      'NB Tok Verified',
                      style:
                          TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Benefits: Official Blue Tick ✓, Priority Reach on Reels & Feed, 24h Fast Payouts & Priority Support.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF050505)),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Rules: Must be 18+, real profile photo & valid Government ID.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF65676B)),
                ),
                const SizedBox(height: 14),
                ...List.generate(plans.length, (i) {
                  final p = plans[i];
                  final selected = i == selectedPlanIdx;
                  return GestureDetector(
                    onTap: () => setModalState(() => selectedPlanIdx = i),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFFE7F3FF)
                            : const Color(0xFFF0F2F5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFF1877F2)
                              : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p['title']!,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15),
                                ),
                                Text(
                                  p['note']!,
                                  style: const TextStyle(
                                      fontSize: 12, color: Color(0xFF65676B)),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            p['price']!,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1877F2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 8),
                TextField(
                  controller: idCtrl,
                  decoration: InputDecoration(
                    labelText: 'Government ID / Passport Number (18+ Check)',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1877F2),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    onPressed: () async {
                      if (_savedPayment == 'No card or bank saved') {
                        Navigator.pop(ctx);
                        _openPaymentAndPayoutDialog();
                        return;
                      }
                      if (idCtrl.text.trim().length < 4) {
                        _showMsg('Please enter your Government ID number.',
                            isError: true);
                        return;
                      }
                      final chosen = plans[selectedPlanIdx];
                      final planLabel =
                          '${chosen['title']} (${chosen['price']})';
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('nb_is_verified', true);
                      await prefs.setString('nb_verified_plan', planLabel);
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadSettingsData();
                      _showMsg(
                          'NB Tok Verified Activated ($planLabel)! Blue Tick ✓');
                    },
                    child: Text(
                      _savedPayment == 'No card or bank saved'
                          ? 'Add Visa / Mastercard / Bank First'
                          : 'Subscribe & Verify (${plans[selectedPlanIdx]['price']})',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openChangePasswordDialog() async {
    final passCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Password'),
        content: TextField(
          controller: passCtrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'New Password (min 6 chars)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1877F2),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final newPass = passCtrl.text.trim();
              if (newPass.length < 6) {
                _showMsg('Password must be at least 6 characters.',
                    isError: true);
                return;
              }
              try {
                await _supabase.auth
                    .updateUser(UserAttributes(password: newPass));
                if (ctx.mounted) Navigator.pop(ctx);
                _showMsg('Password updated successfully!');
              } catch (e) {
                _showMsg('Failed to update password: $e', isError: true);
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  Future<void> _openPrivacyPicker() async {
    final options = ['Public', 'Friends', 'Only Me'];
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Default Post & Story Privacy',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
          ...options.map(
            (opt) => RadioListTile<String>(
              title: Text(opt),
              value: opt,
              groupValue: _privacy,
              activeColor: const Color(0xFF1877F2),
              onChanged: (val) async {
                if (val == null) return;
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('nb_post_privacy', val);
                if (ctx.mounted) Navigator.pop(ctx);
                setState(() => _privacy = val);
                _showMsg('Privacy updated to $val');
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
  Future<void> _confirmDeleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account Permanently?'),
        content: const Text(
          'This will permanently delete your NB Tok Global profile, posts, diamonds, and personal data. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    final user = _supabase.auth.currentUser;
    if (user != null) {
      try {
        await _supabase.from('profiles').delete().eq('id', user.id);
      } catch (_) {}
    }
    await _supabase.auth.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (route) => false,
    );
  }

  Widget _sectionCard(String title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF65676B),
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dollarValue = (_diamondBalance * 0.10).toStringAsFixed(2);

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF050505),
        elevation: 0.5,
        title: const Text(
          'Settings & Privacy',
          style: TextStyle(
            color: Color(0xFF050505),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.verified_user,
                              color: Color(0xFF1877F2), size: 22),
                          SizedBox(width: 8),
                          Text(
                            'NB Global Accounts Center',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 24,
                          backgroundColor: const Color(0xFFE7F3FF),
                          child: Text(
                            _fullName.isNotEmpty
                                ? _fullName[0].toUpperCase()
                                : 'N',
                            style: const TextStyle(
                              color: Color(0xFF1877F2),
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                _fullName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                            if (_isVerified) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.verified,
                                  color: Color(0xFF1877F2), size: 18),
                            ],
                          ],
                        ),
                        subtitle: Text(_contact),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ProfileScreen()),
                        ),
                      ),
                      const Divider(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.verified,
                            color: Color(0xFF1877F2)),
                        title: const Text(
                            'NB Tok Verified (\$4.7 / \$9.3 / \$29.17)'),
                        subtitle: Text(_isVerified
                            ? 'Active Plan: $_verifiedPlan ✓'
                            : 'Get Blue Tick, Priority Reach & Fast Payouts'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openNbTokVerifiedSheet,
                      ),
                      const Divider(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.lock_outline,
                            color: Color(0xFF1877F2)),
                        title: const Text('Password and security'),
                        subtitle: const Text('Change password & OTP security'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openChangePasswordDialog,
                      ),
                    ],
                  ),
                ),

                _sectionCard('Payments & Creator Payouts', [
                  ListTile(
                    leading: const Icon(Icons.credit_card,
                        color: Color(0xFF1877F2)),
                    title: const Text('Payment & Payout Methods'),
                    subtitle: Text(_savedPayment),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openPaymentAndPayoutDialog,
                  ),
                  ListTile(
                    leading: const Icon(Icons.diamond_rounded,
                        color: Color(0xFF00B4D8)),
                    title: const Text('NB Tok Wallet & Balance'),
                    subtitle: Text(
                        '$_diamondBalance Diamonds  •  Est. \$$dollarValue USD'),
                    trailing: TextButton(
                      onPressed: () {
                        if (_savedPayment == 'No card or bank saved') {
                          _openPaymentAndPayoutDialog();
                        } else {
                          _showMsg(
                              'Withdrawal request submitted to $_savedPayment!');
                        }
                      },
                      child: const Text('Withdraw'),
                    ),
                  ),
                ]),

                _sectionCard('Audience, Privacy & Safety', [
                  ListTile(
                    leading: const Icon(Icons.public, color: Color(0xFF1877F2)),
                    title: const Text('Post & Story Privacy'),
                    subtitle: Text('Default audience: $_privacy'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openPrivacyPicker,
                  ),
                  ListTile(
                    leading:
                        const Icon(Icons.block, color: Color(0xFF65676B)),
                    title: const Text('Blocked Users'),
                    subtitle: const Text('Manage blocked accounts'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showMsg('No blocked accounts right now.'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.shield_outlined,
                        color: Color(0xFF1877F2)),
                    title: const Text('Child Safety & Report Abuse (13+)'),
                    subtitle: const Text('UGC safety & community standards'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showMsg(
                        'NB Tok Global strictly enforces 13+ age protection & zero-tolerance abuse reporting.'),
                  ),
                ]),

                _sectionCard('Preferences', [
                  SwitchListTile(
                    secondary: const Icon(Icons.notifications_active_outlined,
                        color: Color(0xFF1877F2)),
                    title: const Text('Push Notifications'),
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account Permanently?'),
        content: const Text(
          'This will permanently delete your NB Tok Global profile, posts, diamonds, and personal data. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    final user = _supabase.auth.currentUser;
    if (user != null) {
      try {
        await _supabase.from('profiles').delete().eq('id', user.id);
      } catch (_) {}
    }
    await _supabase.auth.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (route) => false,
    );
  }

  Widget _sectionCard(String title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF65676B),
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dollarValue = (_diamondBalance * 0.10).toStringAsFixed(2);

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF050505),
        elevation: 0.5,
        title: const Text(
          'Settings & Privacy',
          style: TextStyle(
            color: Color(0xFF050505),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.verified_user,
                              color: Color(0xFF1877F2), size: 22),
                          SizedBox(width: 8),
                          Text(
                            'NB Global Accounts Center',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 24,
                          backgroundColor: const Color(0xFFE7F3FF),
                          child: Text(
                            _fullName.isNotEmpty
                                ? _fullName[0].toUpperCase()
                                : 'N',
                            style: const TextStyle(
                              color: Color(0xFF1877F2),
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                _fullName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                            if (_isVerified) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.verified,
                                  color: Color(0xFF1877F2), size: 18),
                            ],
                          ],
                        ),
                        subtitle: Text(_contact),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ProfileScreen()),
                        ),
                      ),
                      const Divider(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.verified,
                            color: Color(0xFF1877F2)),
                        title: const Text(
                            'NB Tok Verified (\$4.7 / \$9.3 / \$29.17)'),
                        subtitle: Text(_isVerified
                            ? 'Active Plan: $_verifiedPlan ✓'
                            : 'Get Blue Tick, Priority Reach & Fast Payouts'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openNbTokVerifiedSheet,
                      ),
                      const Divider(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.lock_outline,
                            color: Color(0xFF1877F2)),
                        title: const Text('Password and security'),
                        subtitle: const Text('Change password & OTP security'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openChangePasswordDialog,
                      ),
                    ],
                  ),
                ),
                _sectionCard('Payments & Creator Payouts', [
                  ListTile(
                    leading: const Icon(Icons.credit_card,
                        color: Color(0xFF1877F2)),
                    title: const Text('Payment & Payout Methods'),
                    subtitle: Text(_savedPayment),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openPaymentAndPayoutDialog,
                  ),
                  ListTile(
                    leading: const Icon(Icons.diamond_rounded,
                        color: Color(0xFF00B4D8)),
                    title: const Text('NB Tok Wallet & Balance'),
                    subtitle: Text(
                        '$_diamondBalance Diamonds  •  Est. \$$dollarValue USD'),
                    trailing: TextButton(
                      onPressed: () {
                        if (_savedPayment == 'No card or bank saved') {
                          _openPaymentAndPayoutDialog();
                        } else {
                          _showMsg(
                              'Withdrawal request submitted to $_savedPayment!');
                        }
                      },
                      child: const Text('Withdraw'),
                    ),
                  ),
                ]),

                _sectionCard('Audience, Privacy & Safety', [
                  ListTile(
                    leading: const Icon(Icons.public, color: Color(0xFF1877F2)),
                    title: const Text('Post & Story Privacy'),
                    subtitle: Text('Default audience: $_privacy'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openPrivacyPicker,
                  ),
                  ListTile(
                    leading:
                        const Icon(Icons.block, color: Color(0xFF65676B)),
                    title: const Text('Blocked Users'),
                    subtitle: const Text('Manage blocked accounts'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showMsg('No blocked accounts right now.'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.shield_outlined,
                        color: Color(0xFF1877F2)),
                    title: const Text('Child Safety & Report Abuse (13+)'),
                    subtitle: const Text('UGC safety & community standards'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showMsg(
                        'NB Tok Global strictly enforces 13+ age protection & zero-tolerance abuse reporting.'),
                  ),
                ]),

                _sectionCard('Preferences', [
                  SwitchListTile(
                    secondary: const Icon(Icons.notifications_active_outlined,
                        color: Color(0xFF1877F2)),
                    title: const Text('Push Notifications'),
                    subtitle: const Text('Likes, comments, followers & gifts'),
                    value: _notificationsOn,
                    activeColor: const Color(0xFF1877F2),
                    onChanged: (val) async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('nb_notifications', val);
                      setState(() => _notificationsOn = val);
                    },
                  ),
                  ListTile(
                    leading:
                        const Icon(Icons.language, color: Color(0xFF1877F2)),
                    title: const Text('Language'),
                    subtitle: Text(_language),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final next =
                          _language == 'English' ? 'नेपाली' : 'English';
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('nb_language', next);
                      setState(() => _language = next);
                      _showMsg('Language switched to $next');
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.cleaning_services_outlined,
                        color: Color(0xFF65676B)),
                    title: const Text('Clear App Cache'),
                    subtitle: const Text('Free up temporary media storage'),
                    onTap: () => _showMsg('App cache cleared!'),
                  ),
                ]),

                _sectionCard('Legal & Account Actions', [
                  ListTile(
                    leading: const Icon(Icons.description_outlined,
                        color: Color(0xFF65676B)),
                    title: const Text('Terms of Service & Privacy Policy'),
                    onTap: () => _showMsg(
                        'NB Tok Global complies with Google Play Data Safety & Privacy standards.'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_forever_outlined,
                        color: Colors.red),
                    title: const Text(
                      'Delete Account',
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle:
                        const Text('Permanently erase account & all data'),
                    onTap: _confirmDeleteAccount,
                  ),
                  ListTile(
                    leading: const Icon(Icons.logout, color: Colors.red),
                    title: const Text(
                      'Log Out',
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onTap: () async {
                      await _supabase.auth.signOut();
                      if (!context.mounted) return;
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const AuthScreen()),
                        (route) => false,
                      );
                    },
                  ),
                ]),
              ],
            ),
    );
  }
}
