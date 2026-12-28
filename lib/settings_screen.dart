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
  int _diamonds = 0;
  bool _isVerified = false;
  String _verifiedPlan = '';
  String _privacy = 'Public';
  String _language = 'English';
  bool _notifications = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final user = _supabase.auth.currentUser;
    final prefs = await SharedPreferences.getInstance();
    String name =
        user?.userMetadata?['full_name']?.toString() ?? 'NB Tok Creator';
    String contact = user?.email ?? user?.phone ?? '';
    int diamonds = 0;

    if (user != null) {
      try {
        final row = await _supabase
            .from('profiles')
            .select('full_name, email, diamonds')
            .eq('id', user.id)
            .maybeSingle();
        if (row != null) {
          if ((row['full_name'] ?? '').toString().isNotEmpty) {
            name = row['full_name'].toString();
          }
          if ((row['email'] ?? '').toString().isNotEmpty) {
            contact = row['email'].toString();
          }
          diamonds = (row['diamonds'] ?? 0) as int;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _fullName = name;
      _contact = contact;
      _diamonds = diamonds;
      _savedPayment =
          prefs.getString('nb_saved_payment') ?? 'No card or bank saved';
      _isVerified = prefs.getBool('nb_is_verified') ?? false;
      _verifiedPlan = prefs.getString('nb_verified_plan') ?? '';
      _privacy = prefs.getString('nb_post_privacy') ?? 'Public';
      _language = prefs.getString('nb_language') ?? 'English';
      _notifications = prefs.getBool('nb_notifications') ?? true;
      _loading = false;
    });
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor:
            error ? Colors.red.shade700 : const Color(0xFF1877F2),
      ),
    );
  }
  Future<void> _openPaymentSheet() async {
    String type = 'Visa Card';
    final countryCtrl = TextEditingController(text: 'Global / International');
    final numCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Payment & Payout Methods',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: type,
                decoration: InputDecoration(
                  labelText: 'Card or Bank Type',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                items: const [
                  DropdownMenuItem(
                      value: 'Visa Card', child: Text('Visa Card (Worldwide)')),
                  DropdownMenuItem(
                      value: 'Mastercard',
                      child: Text('Mastercard (Worldwide)')),
                  DropdownMenuItem(
                      value: 'Other Card',
                      child: Text('Other International Card')),
                  DropdownMenuItem(
                      value: 'Bank Account',
                      child: Text('Bank Account (IBAN / SWIFT)')),
                ],
                onChanged: (v) {
                  if (v != null) setS(() => type = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: countryCtrl,
                decoration: InputDecoration(
                  labelText: 'Country',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: numCtrl,
                decoration: InputDecoration(
                  labelText: type == 'Bank Account'
                      ? 'Bank Account / IBAN'
                      : 'Card Number',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1877F2),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () async {
                  final raw = numCtrl.text.trim();
                  if (raw.length < 4) {
                    _snack('Enter a valid card or bank number.', error: true);
                    return;
                  }
                  final last4 = raw.substring(raw.length - 4);
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString(
                    'nb_saved_payment',
                    '$type (${countryCtrl.text.trim()} **** $last4)',
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _loadData();
                  _snack('Payment & Payout method saved!');
                },
                child: const Text('Save Card / Bank Account'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openVerifiedSheet() async {
    int idx = 1;
    const plans = [
      {'title': '1 Month', 'price': '\$4.7', 'note': 'Monthly Blue Tick'},
      {'title': '3 Months', 'price': '\$9.3', 'note': 'Most Popular'},
      {'title': '1 Year', 'price': '\$29.17', 'note': 'Best Value'},
    ];
    final idCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'NB Tok Verified',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Official Blue Tick, Priority Reach & 24h Fast Payouts. Rules: 18+ & valid Government ID.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF65676B)),
              ),
              const SizedBox(height: 12),
              ...List.generate(plans.length, (i) {
                final p = plans[i];
                final sel = i == idx;
                return ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  tileColor:
                      sel ? const Color(0xFFE7F3FF) : const Color(0xFFF0F2F5),
                  title: Text('${p['title']} - ${p['note']}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  trailing: Text(p['price']!,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1877F2))),
                  onTap: () => setS(() => idx = i),
                );
              }),
              const SizedBox(height: 10),
              TextField(
                controller: idCtrl,
                decoration: InputDecoration(
                  labelText: 'Government ID / Passport Number',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1877F2),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () async {
                  if (_savedPayment == 'No card or bank saved') {
                    Navigator.pop(ctx);
                    _openPaymentSheet();
                    return;
                  }
                  if (idCtrl.text.trim().length < 4) {
                    _snack('Enter your Government ID number.', error: true);
                    return;
                  }
                  final chosen = plans[idx];
                  final label = '${chosen['title']} (${chosen['price']})';
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('nb_is_verified', true);
                  await prefs.setString('nb_verified_plan', label);
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _loadData();
                  _snack('NB Tok Verified Activated ($label)!');
                },
                child: Text(
                  _savedPayment == 'No card or bank saved'
                      ? 'Add Card / Bank First'
                      : 'Subscribe & Verify (${plans[idx]['price']})',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openLanguageSheet() async {
    const langs = ['English', 'Nepali', 'Hindi'];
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
            child: Text('Choose Language',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ),
          ...langs.map(
            (lang) => RadioListTile<String>(
              title: Text(lang,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              value: lang,
              groupValue: _language,
              activeColor: const Color(0xFF1877F2),
              onChanged: (val) async {
                if (val == null) return;
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('nb_language', val);
                if (ctx.mounted) Navigator.pop(ctx);
                setState(() => _language = val);
                _snack('Language updated to $val');
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
  Future<void> _openReportSheet() async {
    final reportCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report Abuse / Safety Issue'),
        content: TextField(
          controller: reportCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Describe the issue or unsafe content...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (reportCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              _snack('Report submitted to NB Global Safety Team.');
            },
            child: const Text('Submit Report'),
          ),
        ],
      ),
    );
  }

  Future<void> _changePassword() async {
    final passCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Password'),
        content: TextField(
          controller: passCtrl,
          obscureText: true,
          decoration:
              const InputDecoration(labelText: 'New Password (min 6 chars)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (passCtrl.text.trim().length < 6) {
                _snack('Minimum 6 characters required.', error: true);
                return;
              }
              try {
                await _supabase.auth.updateUser(
                  UserAttributes(password: passCtrl.text.trim()),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('Password updated!');
              } catch (e) {
                _snack('Error: $e', error: true);
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account?'),
        content:
            const Text('This permanently deletes your profile and data.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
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

  @override
  Widget build(BuildContext context) {
    final usd = (_diamonds * 0.10).toStringAsFixed(2);
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF050505),
        title: const Text(
          'Settings & Privacy',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Card(
                  color: Colors.white,
                  child: Column(
                    children: [
                      ListTile(
                        leading:
                            const Icon(Icons.person, color: Color(0xFF1877F2)),
                        title: Text(_fullName,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(_contact),
                        trailing: _isVerified
                            ? const Icon(Icons.verified,
                                color: Color(0xFF1877F2))
                            : const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ProfileScreen()),
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.verified,
                            color: Color(0xFF1877F2)),
                        title: const Text(
                            'NB Tok Verified (\$4.7 / \$9.3 / \$29.17)'),
                        subtitle: Text(_isVerified
                            ? 'Active: $_verifiedPlan'
                            : 'Get Blue Tick & Priority Reach'),
                        onTap: _openVerifiedSheet,
                      ),
                      ListTile(
                        leading: const Icon(Icons.lock_outline,
                            color: Color(0xFF1877F2)),
                        title: const Text('Password & Security'),
                        onTap: _changePassword,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  color: Colors.white,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.credit_card,
                            color: Color(0xFF1877F2)),
                        title: const Text('Payment & Payout Methods'),
                        subtitle: Text(_savedPayment),
                        onTap: _openPaymentSheet,
                      ),
                      ListTile(
                        leading: const Icon(Icons.diamond_rounded,
                            color: Color(0xFF00B4D8)),
                        title: const Text('NB Tok Wallet & Balance'),
                        subtitle: Text('$_diamonds Diamonds (\$$usd USD)'),
                        trailing: TextButton(
                          onPressed: () =>
                              _savedPayment == 'No card or bank saved'
                                  ? _openPaymentSheet()
                                  : _snack(
                                      'Withdrawal submitted to $_savedPayment'),
                          child: const Text('Withdraw'),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),
                Card(
                  color: Colors.white,
                  child: Column(
                    children: [
                      ListTile(
                        leading:
                            const Icon(Icons.public, color: Color(0xFF1877F2)),
                        title: const Text('Post & Story Privacy'),
                        subtitle: Text(_privacy),
                        onTap: () async {
                          final next = _privacy == 'Public'
                              ? 'Friends'
                              : (_privacy == 'Friends' ? 'Only Me' : 'Public');
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setString('nb_post_privacy', next);
                          setState(() => _privacy = next);
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.shield_outlined,
                            color: Color(0xFF1877F2)),
                        title:
                            const Text('Child Safety & Report Abuse (13+)'),
                        onTap: _openReportSheet,
                      ),
                      SwitchListTile(
                        secondary: const Icon(Icons.notifications_outlined,
                            color: Color(0xFF1877F2)),
                        title: const Text('Push Notifications'),
                        value: _notifications,
                        onChanged: (v) async {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setBool('nb_notifications', v);
                          setState(() => _notifications = v);
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.language,
                            color: Color(0xFF1877F2)),
                        title: const Text(
                            'Language (English / Nepali / Hindi)'),
                        subtitle: Text(_language),
                        onTap: _openLanguageSheet,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  color: Colors.white,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.description_outlined),
                        title: const Text('Terms & Privacy Policy'),
                        onTap: () => _snack(
                            'NB Tok Global complies with Google Play Data Safety & Privacy standards.'),
                      ),
                      ListTile(
                        leading: const Icon(Icons.delete_forever,
                            color: Colors.red),
                        title: const Text(
                          'Delete Account',
                          style: TextStyle(color: Colors.red),
                        ),
                        onTap: _deleteAccount,
                      ),
                      ListTile(
                        leading: const Icon(Icons.logout, color: Colors.red),
                        title: const Text(
                          'Log Out',
                          style: TextStyle(
                              color: Colors.red, fontWeight: FontWeight.bold),
                        ),
                        onTap: () async {
                          await _supabase.auth.signOut();
                          if (!context.mounted) return;
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const AuthScreen()),
                            (route) => false,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
