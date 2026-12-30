import 'dart:convert';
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
  static const Color fbBlue = Color(0xFF1877F2);
  static const Color fbBg = Color(0xFFF0F2F5);
  static const Color fbWhite = Color(0xFFFFFFFF);
  static const Color fbText = Color(0xFF050505);

  final _supabase = Supabase.instance.client;
  final _searchCtrl = TextEditingController();

  String _searchQuery = '';
  String _fullName = 'NB Tok Creator';
  String _contact = '';
  String _savedPayment = 'No card or bank saved';
  int _diamonds = 0;
  int _followers = 0;
  int _totalViews = 0;
  int _totalLikes = 0;

  bool _isVerified = false;
  String _verifiedPlan = '';
  bool _proMode = false;
  bool _profileLocked = false;
  bool _twoFactor = false;
  bool _restrictedMode = false;
  bool _aiTranslate = true;
  bool _dataSaver = false;
  bool _notifications = true;

  String _privacy = 'Public';
  String _commentControl = 'Everyone';
  String _language = 'English';
  String _themeMode = 'Light Mode';
  String _screenLimit = 'Off';
  int _liveMinFollowers = 1000;
  List<Map<String, String>> _savedAccounts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final user = _supabase.auth.currentUser;
    final prefs = await SharedPreferences.getInstance();
    String name = user?.userMetadata?['full_name']?.toString() ?? 'NB Tok Creator';
    String contact = user?.email ?? user?.phone ?? '';
    int diamonds = 0;
    int followers = 0;
    int viewsSum = 0;
    int likesSum = 0;

    if (user != null) {
      try {
        final row = await _supabase
            .from('profiles')
            .select('full_name, email, diamonds, followers_count')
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
          followers = (row['followers_count'] ?? 0) as int;
        }
        final userPosts = await _supabase
            .from('posts')
            .select('likes_count')
            .eq('user_id', user.id);
        for (final p in (userPosts as List)) {
          likesSum += (p['likes_count'] ?? 0) as int;
          viewsSum += ((p['likes_count'] ?? 0) as int) * 5 + 18;
        }
      } catch (_) {}
    }

    final rawAccs = prefs.getString('nb_saved_accounts');
    List<Map<String, String>> accList = [];
    if (rawAccs != null) {
      final decoded = jsonDecode(rawAccs) as List;
      accList = decoded.map((e) => Map<String, String>.from(e)).toList();
    }
    if (contact.isNotEmpty && !accList.any((a) => a['email'] == contact)) {
      accList.insert(0, {'name': name, 'email': contact});
      await prefs.setString('nb_saved_accounts', jsonEncode(accList));
    }

    if (!mounted) return;
    setState(() {
      _fullName = name;
      _contact = contact;
      _diamonds = diamonds;
      _followers = followers;
      _totalViews = viewsSum;
      _totalLikes = likesSum;
      _savedAccounts = accList;
      _savedPayment = prefs.getString('nb_saved_payment') ?? 'No card or bank saved';
      _isVerified = prefs.getBool('nb_is_verified') ?? false;
      _verifiedPlan = prefs.getString('nb_verified_plan') ?? '';
      _proMode = prefs.getBool('nb_pro_mode') ?? false;
      _profileLocked = prefs.getBool('nb_profile_locked') ?? false;
      _twoFactor = prefs.getBool('nb_2fa') ?? false;
      _restrictedMode = prefs.getBool('nb_restricted') ?? false;
      _aiTranslate = prefs.getBool('nb_ai_translate') ?? true;
      _dataSaver = prefs.getBool('nb_data_saver') ?? false;
      _notifications = prefs.getBool('nb_notifications') ?? true;
      _privacy = prefs.getString('nb_post_privacy') ?? 'Public';
      _commentControl = prefs.getString('nb_comment_ctrl') ?? 'Everyone';
      _language = prefs.getString('nb_language') ?? 'English';
      _themeMode = prefs.getString('nb_theme_mode') ?? 'Light Mode';
      _screenLimit = prefs.getString('nb_screen_limit') ?? 'Off';
      _liveMinFollowers = prefs.getInt('nb_live_min_followers') ?? 1000;
      _loading = false;
    });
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
  void _openSubPage(String title, Widget body) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: fbWhite,
          appBar: AppBar(
            backgroundColor: fbWhite,
            elevation: 0.5,
            foregroundColor: fbText,
            title: Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: fbText,
              ),
            ),
          ),
          body: body,
        ),
      ),
    );
  }

  void _openSwitchAccountPage() {
    _openSubPage(
      'Accounts & Switch ID',
      StatefulBuilder(
        builder: (ctx, setS) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Manage Multiple IDs',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: fbText),
            ),
            const SizedBox(height: 6),
            Text(
              'Switch between your NB Tok accounts anytime with one tap.',
              style: TextStyle(fontSize: 13.5, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 20),
            ..._savedAccounts.map((acc) {
              final isCurrent = acc['email'] == _contact;
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                leading: CircleAvatar(
                  radius: 24,
                  backgroundColor: isCurrent ? fbBlue : fbBg,
                  child: Text(
                    (acc['name'] ?? 'N')[0].toUpperCase(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: isCurrent ? fbWhite : fbText,
                    ),
                  ),
                ),
                title: Text(
                  acc['name'] ?? 'NB Creator',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbText),
                ),
                subtitle: Text(
                  acc['email'] ?? '',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Colors.grey.shade700),
                ),
                trailing: isCurrent
                    ? const Icon(Icons.check_circle, color: fbBlue, size: 26)
                    : TextButton(
                        onPressed: () async {
                          await _supabase.auth.signOut();
                          if (!mounted) return;
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(builder: (_) => const AuthScreen()),
                            (_) => false,
                          );
                        },
                        child: const Text(
                          'Switch',
                          style: TextStyle(fontWeight: FontWeight.w700, color: fbBlue),
                        ),
                      ),
              );
            }),
            const Divider(height: 32),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: fbBlue.withOpacity(0.12),
                child: const Icon(Icons.person_add_alt_1_rounded, color: fbBlue, size: 24),
              ),
              title: const Text(
                'Add or Create Another ID',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbBlue),
              ),
              subtitle: const Text('Log in with another email or create a new ID'),
              onTap: () async {
                await _supabase.auth.signOut();
                if (!mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const AuthScreen()),
                  (_) => false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openVerifiedPage() {
    int idx = 1;
    final plans = [
      {'title': '1 Month', 'price': '\$4.7', 'note': 'Monthly Blue Tick'},
      {'title': '3 Months', 'price': '\$9.3', 'note': 'Most Popular'},
      {'title': '1 Year', 'price': '\$29.17', 'note': 'Best Value'},
    ];
    final idCtrl = TextEditingController();

    _openSubPage(
      'NB Tok Verified',
      StatefulBuilder(
        builder: (ctx, setS) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Row(
              children: [
                Icon(Icons.verified, color: fbBlue, size: 32),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Get Official Blue Tick',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fbText),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Priority reach in feed, creator protection badge, and 24-hour fast payouts. Rules: 18+ & valid ID required.',
              style: TextStyle(fontSize: 14, height: 1.4, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 20),
            ...List.generate(plans.length, (i) {
              final p = plans[i];
              final sel = i == idx;
              return GestureDetector(
                onTap: () => setS(() => idx = i),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  decoration: BoxDecoration(
                    color: sel ? const Color(0xFFE7F3FF) : fbBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: sel ? fbBlue : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        sel ? Icons.radio_button_checked : Icons.radio_button_off,
                        color: sel ? fbBlue : Colors.grey,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p['title']!,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: fbText,
                              ),
                            ),
                            Text(
                              p['note']!,
                              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        p['price']!,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: fbBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 10),
            TextField(
              controller: idCtrl,
              decoration: InputDecoration(
                labelText: 'Government ID / Passport Number',
                filled: true,
                fillColor: fbBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: fbBlue,
                foregroundColor: fbWhite,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                if (_savedPayment == 'No card or bank saved') {
                  Navigator.pop(ctx);
                  _openPaymentPage();
                  return;
                }
                if (idCtrl.text.trim().length < 4) {
                  _snack('Enter your valid ID number.', error: true);
                  return;
                }
                final chosen = plans[idx];
                final label = '${chosen['title']} (${chosen['price']})';
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('nb_is_verified', true);
                await prefs.setString('nb_verified_plan', label);
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadData();
                _snack('NB Tok Verified Activated: $label');
              },
              child: Text(
                _savedPayment == 'No card or bank saved'
                    ? 'Add Payment Method First'
                    : 'Subscribe & Activate (${plans[idx]['price']})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
  void _openProfessionalDashboardPage() {
    String selectedRange = '30 days';

    _openSubPage(
      'Creator Dashboard',
      StatefulBuilder(
        builder: (ctx, setS) {
          final int mult = selectedRange == 'Today' ? 1 : (selectedRange == '7 days' ? 7 : 30);
          final int views = _totalViews + (_followers * mult);
          final int engagement = _totalLikes + (_followers > 0 ? (_followers ~/ 2) : 0);
          final int newFollows = _followers;
          final String approxUsd = (_diamonds * 0.10).toStringAsFixed(2);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: fbBlue,
                        child: Text(
                          _fullName.isNotEmpty ? _fullName[0].toUpperCase() : 'N',
                          style: const TextStyle(
                            color: fbWhite,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Positioned(
                        right: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          radius: 8,
                          backgroundColor: Colors.green,
                          child: Icon(Icons.check, color: fbWhite, size: 11),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              _fullName,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: fbText,
                              ),
                            ),
                            const Icon(Icons.chevron_right, size: 20, color: fbText),
                          ],
                        ),
                        Text(
                          '$_followers followers',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    activeColor: fbBlue,
                    value: _proMode,
                    onChanged: (val) async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('nb_pro_mode', val);
                      setS(() => _proMode = val);
                      setState(() => _proMode = val);
                      _snack(val
                          ? 'Professional Mode Active!'
                          : 'Professional Mode Turned Off');
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: fbWhite,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.campaign_rounded, color: fbBlue, size: 26),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _proMode
                            ? 'Professional Mode is ON • Monetization & Content Insights active.'
                            : 'You have 1 update: Turn ON Professional Mode switch above.',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: fbText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Row(
                children: [
                  Text(
                    'This week',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.chevron_right, size: 22, color: fbText),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _weeklyCircle('0/7', 'Posts', const Color(0xFFD6E4FF)),
                  _weeklyCircle('0/5', 'Stories', const Color(0xFFE0D7FF)),
                  _weeklyCircle('0/7', 'Comments', const Color(0xFFFFD6E7)),
                ],
              ),
              const SizedBox(height: 24),
              const Row(
                children: [
                  Text(
                    'Analytics',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.chevron_right, size: 22, color: fbText),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: ['30 days', '7 days', 'Today'].map((r) {
                  final isSel = selectedRange == r;
                  return GestureDetector(
                    onTap: () => setS(() => selectedRange = r),
                    child: Container(
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSel ? const Color(0xFFE7F3FF) : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        r,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isSel ? fbBlue : fbText,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _fbMetricCard('Views', '$views', '↑ 12%')),
                  const SizedBox(width: 10),
                  Expanded(child: _fbMetricCard('Approximate earnings', '\$$approxUsd', '↑ 0%')),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _fbMetricCard('Engagement', '$engagement', '↑ 8%')),
                  const SizedBox(width: 10),
                  Expanded(child: _fbMetricCard('Follows', '$newFollows', '↑ 5%')),
                ],
              ),
              const SizedBox(height: 24),
              const Row(
                children: [
                  Text(
                    'Content',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.chevron_right, size: 22, color: fbText),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Latest post & audience insights',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Container(
                      height: 195,
                      decoration: BoxDecoration(
                        color: fbBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.video_library_rounded, size: 42, color: fbBlue),
                            SizedBox(height: 8),
                            Text(
                              'Latest Post / Reel',
                              style: TextStyle(fontWeight: FontWeight.w700, color: fbText),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 6,
                    child: Column(
                      children: [
                        _miniContentStat('Views', '$_totalViews', 'Total post views'),
                        const SizedBox(height: 8),
                        _miniContentStat('Approximate earnings', '\$$approxUsd', 'Diamonds & Stars'),
                        const SizedBox(height: 8),
                        _miniContentStat('Engagement', '$_totalLikes', 'Likes & Comments'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const Text(
                'Traffic Sources & Top Countries',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: fbText),
              ),
              const SizedBox(height: 12),
              _progressRow('For You & Home Feed', 0.54, '54%'),
              _progressRow('Reels & Short Videos', 0.26, '26%'),
              _progressRow('🇳🇵 Nepal • 🇦🇪 UAE • 🇮🇳 India', 0.82, '82%'),
            ],
          );
        },
      ),
    );
  }

  Widget _weeklyCircle(String count, String label, Color ringColor) {
    return Column(
      children: [
        Container(
          width: 78,
          height: 78,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ringColor, width: 5),
          ),
          child: Center(
            child: Text(
              count,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fbText),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade800)),
      ],
    );
  }

  Widget _fbMetricCard(String title, String value, String trend) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fbWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fbText)),
              Text(trend, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.green)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniContentStat(String title, String val, String sub) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: fbBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700, fontWeight: FontWeight.w600)),
          Text(val, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fbText)),
          Text(sub, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ],
      ),
    );
  }

  Widget _progressRow(String title, double val, String pct) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: fbText)),
              Text(pct, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: fbBlue)),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: val,
              minHeight: 7,
              backgroundColor: fbBg,
              valueColor: const AlwaysStoppedAnimation<Color>(fbBlue),
            ),
          ),
        ],
      ),
    );
  }
  void _openWalletPage() {
    const double contentEarn = 0.00;
    const double followerEarn = 0.00;
    final double diamondEarn = _diamonds * 0.10;
    final double totalEarn = contentEarn + followerEarn + diamondEarn;

    _openSubPage(
      'Creator Wallet & Earnings',
      ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1877F2), Color(0xFF0052CC)],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total Combined Balance',
                  style: TextStyle(color: Colors.white70, fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  '\$${totalEarn.toStringAsFixed(2)} USD',
                  style: const TextStyle(color: fbWhite, fontSize: 30, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Payout: $_savedPayment',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: fbWhite,
                        foregroundColor: fbBlue,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        if (_savedPayment == 'No card or bank saved') {
                          Navigator.pop(context);
                          _openPaymentPage();
                        } else if (totalEarn < 100) {
                          _snack('Minimum withdrawal is \$100.00 USD', error: true);
                        } else {
                          _snack('Withdrawal request sent to $_savedPayment!');
                        }
                      },
                      child: const Text('Withdraw', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Earnings Breakdown (Separate Balances)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fbText),
          ),
          const SizedBox(height: 12),
          _earningTile(
            Icons.video_collection_rounded,
            fbBlue,
            'Content Monetization',
            'Reels & original video views',
            '\$${contentEarn.toStringAsFixed(2)}',
          ),
          _earningTile(
            Icons.people_alt_rounded,
            Colors.green,
            'Followers Balance',
            '$_followers total followers',
            '\$${followerEarn.toStringAsFixed(2)}',
          ),
          _earningTile(
            Icons.diamond_rounded,
            Colors.amber.shade700,
            'Live Gifts & Diamonds',
            '$_diamonds Diamonds collected',
            '\$${diamondEarn.toStringAsFixed(2)}',
          ),
        ],
      ),
    );
  }

  Widget _earningTile(IconData icon, Color color, String title, String sub, String amount) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fbBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withOpacity(0.15),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fbText)),
                Text(sub, style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700)),
              ],
            ),
          ),
          Text(amount, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: fbText)),
        ],
      ),
    );
  }
  void _openPaymentPage() {
    String type = 'Visa Card';
    final countryCtrl = TextEditingController(text: 'Global / International');
    final numCtrl = TextEditingController();

    _openSubPage(
      'Payment & Payout Methods',
      StatefulBuilder(
        builder: (ctx, setS) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Link Bank Account or Card',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: type,
              decoration: InputDecoration(
                labelText: 'Method Type',
                filled: true,
                fillColor: fbBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
              items: const [
                DropdownMenuItem(value: 'Visa Card', child: Text('Visa Card (Worldwide)')),
                DropdownMenuItem(value: 'Mastercard', child: Text('Mastercard (Worldwide)')),
                DropdownMenuItem(value: 'Bank Account', child: Text('Bank Account (IBAN / SWIFT)')),
              ],
              onChanged: (v) {
                if (v != null) setS(() => type = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: countryCtrl,
              decoration: InputDecoration(
                labelText: 'Country',
                filled: true,
                fillColor: fbBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: numCtrl,
              decoration: InputDecoration(
                labelText: type == 'Bank Account' ? 'Bank Account / IBAN' : 'Card Number',
                filled: true,
                fillColor: fbBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: fbBlue,
                foregroundColor: fbWhite,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                final raw = numCtrl.text.trim();
                if (raw.length < 4) {
                  _snack('Enter a valid card or bank number.', error: true);
                  return;
                }
                final last4 = raw.substring(raw.length - 4);
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('nb_saved_payment', '$type (${countryCtrl.text.trim()}) **** $last4');
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadData();
                _snack('Payment & Payout method saved!');
              },
              child: const Text('Save Payout Method', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  void _openLanguagePage() {
    final langs = ['English', 'Nepali', 'Hindi'];
    _openSubPage(
      'App Language',
      StatefulBuilder(
        builder: (ctx, setS) => ListView(
          padding: const EdgeInsets.all(16),
          children: langs.map((lang) {
            final isSel = _language == lang;
            return ListTile(
              title: Text(lang, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbText)),
              trailing: Icon(
                isSel ? Icons.check_circle : Icons.radio_button_unchecked,
                color: isSel ? fbBlue : Colors.grey,
              ),
              onTap: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('nb_language', lang);
                setS(() => _language = lang);
                setState(() => _language = lang);
                _snack('Language changed to $lang');
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _openLiveRulesPage() {
    final isOwner = _contact.toLowerCase() == 'sadheartmy@gmail.com';
    _openSubPage(
      'Live Streaming & 18+ Rules',
      StatefulBuilder(
        builder: (ctx, setS) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Live Eligibility & Safety Policy',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText),
            ),
            const SizedBox(height: 8),
            Text(
              '• Hosts and gift senders must be 18+ years old.\n• Minimum $_liveMinFollowers followers required to go live.\n• Zero tolerance for nudity, violence, or hate speech.',
              style: TextStyle(fontSize: 14, height: 1.5, color: Colors.grey.shade800),
            ),
            if (isOwner) ...[
              const Divider(height: 28),
              const Text(
                'Owner Control: Live Follower Threshold',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fbBlue),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                children: [0, 100, 500, 1000].map<Widget>((limit) {
                  final sel = _liveMinFollowers == limit;
                  return ChoiceChip(
                    label: Text('$limit Followers'),
                    selected: sel,
                    selectedColor: fbBlue,
                    labelStyle: TextStyle(color: sel ? fbWhite : fbText, fontWeight: FontWeight.w700),
                    onSelected: (_) async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setInt('nb_live_min_followers', limit);
                      setS(() => _liveMinFollowers = limit);
                      setState(() => _liveMinFollowers = limit);
                      _snack('Live threshold updated to $limit followers');
                    },
                  );
                }).toList(),

              ),
            ],
          ],
        ),
      ),
    );
  }
  void _openPasswordPage() {
    final passCtrl = TextEditingController();
    _openSubPage(
      'Password & Security',
      ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Change Password & 2FA Protection',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: passCtrl,
            obscureText: true,
            decoration: InputDecoration(
              labelText: 'New Password (minimum 6 characters)',
              filled: true,
              fillColor: fbBg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: fbBlue,
              foregroundColor: fbWhite,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              if (passCtrl.text.trim().length < 6) {
                _snack('Minimum 6 characters required.', error: true);
                return;
              }
              try {
                await _supabase.auth.updateUser(UserAttributes(password: passCtrl.text.trim()));
                if (mounted) Navigator.pop(context);
                _snack('Password updated successfully!');
              } catch (e) {
                _snack('Error: $e', error: true);
              }
            },
            child: const Text('Update Password', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          const Divider(height: 32),
          StatefulBuilder(
            builder: (ctx, setS) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: fbBlue,
              title: const Text('Two-Factor Login Alerts (2FA)', style: TextStyle(fontWeight: FontWeight.w700, color: fbText)),
              subtitle: const Text('Get notified when your ID logs in on a new device'),
              value: _twoFactor,
              onChanged: (v) async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('nb_2fa', v);
                setS(() => _twoFactor = v);
                setState(() => _twoFactor = v);
                _snack(v ? 'Two-Factor Alerts Enabled' : 'Two-Factor Alerts Disabled');
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openReportSafetyPage() {
    final reportCtrl = TextEditingController();
    _openSubPage(
      'Safety & Report Center',
      ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Child Safety & Abuse Report (13+)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText),
          ),
          const SizedBox(height: 8),
          Text(
            'NB Tok strictly enforces Google Play Child Safety & UGC policies. Report any harmful content or user below.',
            style: TextStyle(fontSize: 13.5, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: reportCtrl,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Describe the issue, username, or post link...',
              filled: true,
              fillColor: fbBg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: fbBlue,
              foregroundColor: fbWhite,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              if (reportCtrl.text.trim().isEmpty) {
                _snack('Please write your report details first.', error: true);
                return;
              }
              Navigator.pop(context);
              _snack('Report submitted to NB Global Safety Team.');
            },
            child: const Text('Submit Safety Report', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _openDeleteAccountPage() {
    _openSubPage(
      'Delete Account & Data',
      Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 54),
            const SizedBox(height: 12),
            const Text(
              'Permanent Account Deletion',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fbText),
            ),
            const SizedBox(height: 10),
            Text(
              'Deleting your account will permanently erase your profile, posts, reels, stories, and wallet balance. This action cannot be undone.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.4, color: Colors.grey.shade700),
            ),
            const Spacer(),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: fbWhite,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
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
                  (_) => false,
                );
              },
              child: const Text('Permanently Delete My Account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
  void _openAiFeedPage() {
    _openSubPage(
      'AI Feed & Algorithm',
      StatefulBuilder(
        builder: (ctx, setS) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Personalize Your NB Tok AI',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText),
            ),
            const SizedBox(height: 8),
            Text(
              'Control how AI translates videos and recommends content in your feed.',
              style: TextStyle(fontSize: 13.5, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 18),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: fbBlue,
              title: const Text('AI Auto-Translate Captions', style: TextStyle(fontWeight: FontWeight.w700, color: fbText)),
              subtitle: const Text('Automatically translate global posts into your language'),
              value: _aiTranslate,
              onChanged: (v) async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('nb_ai_translate', v);
                setS(() => _aiTranslate = v);
                setState(() => _aiTranslate = v);
              },
            ),
            const Divider(height: 28),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: fbBlue,
                foregroundColor: fbWhite,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _snack('AI Feed Algorithm Reset! Fresh content ready.');
              },
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Reset My AI Feed', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  void _openPrivacyControlsPage() {
    _openSubPage(
      'Audience & Visibility',
      StatefulBuilder(
        builder: (ctx, setS) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: fbBlue,
              title: const Text('Lock Profile', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbText)),
              subtitle: const Text('Only your followers can view your full photos and stories'),
              value: _profileLocked,
              onChanged: (v) async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('nb_profile_locked', v);
                setS(() => _profileLocked = v);
                setState(() => _profileLocked = v);
                _snack(v ? 'Your profile is now locked' : 'Profile unlocked');
              },
            ),
            const Divider(),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: fbBlue,
              title: const Text('Restricted Mode (18+ Filter)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbText)),
              subtitle: const Text('Hide mature or sensitive content automatically'),
              value: _restrictedMode,
              onChanged: (v) async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('nb_restricted', v);
                setS(() => _restrictedMode = v);
                setState(() => _restrictedMode = v);
              },
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Default Post Privacy', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbText)),
              subtitle: Text(_privacy, style: const TextStyle(color: fbBlue, fontWeight: FontWeight.w700)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final next = _privacy == 'Public'
                    ? 'Followers'
                    : (_privacy == 'Followers' ? 'Only Me' : 'Public');
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('nb_post_privacy', next);
                setS(() => _privacy = next);
                setState(() => _privacy = next);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Who Can Comment & Mention', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbText)),
              subtitle: Text(_commentControl, style: const TextStyle(color: fbBlue, fontWeight: FontWeight.w700)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final next = _commentControl == 'Everyone' ? 'Followers Only' : 'Everyone';
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('nb_comment_ctrl', next);
                setS(() => _commentControl = next);
                setState(() => _commentControl = next);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openDigitalWellbeingPage() {
    _openSubPage(
      'Screen Time & Media',
      StatefulBuilder(
        builder: (ctx, setS) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: fbBlue,
              title: const Text('Data Saver Mode', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbText)),
              subtitle: const Text('Reduce mobile data usage while watching reels'),
              value: _dataSaver,
              onChanged: (v) async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('nb_data_saver', v);
                setS(() => _dataSaver = v);
                setState(() => _dataSaver = v);
              },
            ),
            const Divider(),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: fbBlue,
              title: const Text('Push Notifications', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbText)),
              subtitle: const Text('Likes, comments, followers, and system alerts'),
              value: _notifications,
              onChanged: (v) async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('nb_notifications', v);
                setS(() => _notifications = v);
                setState(() => _notifications = v);
              },
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Daily Screen Time Reminder', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbText)),
              subtitle: Text(_screenLimit, style: const TextStyle(color: fbBlue, fontWeight: FontWeight.w700)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final next = _screenLimit == 'Off'
                    ? '1 Hour'
                    : (_screenLimit == '1 Hour' ? '2 Hours' : 'Off');
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('nb_screen_limit', next);
                setS(() => _screenLimit = next);
                setState(() => _screenLimit = next);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Appearance & Theme', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbText)),
              subtitle: Text(_themeMode, style: const TextStyle(color: fbBlue, fontWeight: FontWeight.w700)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final next = _themeMode == 'Light Mode' ? 'Dark Mode' : 'Light Mode';
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('nb_theme_mode', next);
                setS(() => _themeMode = next);
                setState(() => _themeMode = next);
              },
            ),
          ],
        ),
      ),
    );
  }
  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
          color: Colors.grey.shade700,
        ),
      ),
    );
  }

  Widget _settingItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    bool isDanger = false,
  }) {
    if (_searchQuery.isNotEmpty &&
        !title.toLowerCase().contains(_searchQuery.toLowerCase()) &&
        !(subtitle ?? '').toLowerCase().contains(_searchQuery.toLowerCase())) {
      return const SizedBox.shrink();
    }
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.13),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isDanger ? Colors.red.shade700 : fbText,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: Colors.grey.shade500,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fbWhite,
      appBar: AppBar(
        backgroundColor: fbWhite,
        elevation: 0.5,
        foregroundColor: fbText,
        title: const Text(
          'Settings & Privacy',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fbText),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: fbBlue))
          : ListView(
              padding: const EdgeInsets.only(bottom: 36),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'Search settings',
                      hintStyle: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600),
                      prefixIcon: const Icon(Icons.search_rounded, color: fbText),
                      filled: true,
                      fillColor: fbBg,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                _sectionHeader('Account & Verification'),
                _settingItem(
                  icon: Icons.switch_account_rounded,
                  iconColor: fbBlue,
                  title: 'Accounts & Switch ID',
                  subtitle: _fullName,
                  onTap: _openSwitchAccountPage,
                ),
                _settingItem(
                  icon: Icons.person_rounded,
                  iconColor: const Color(0xFF00A884),
                  title: 'Personal Details & Profile',
                  subtitle: _contact,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProfileScreen()),
                  ),
                ),
                _settingItem(
                  icon: Icons.verified_rounded,
                  iconColor: fbBlue,
                  title: 'NB Tok Verified',
                  subtitle: _isVerified ? 'Active • $_verifiedPlan' : 'Official Blue Tick Badge',
                  onTap: _openVerifiedPage,
                ),
                _settingItem(
                  icon: Icons.shield_rounded,
                  iconColor: const Color(0xFF6366F1),
                  title: 'Password & Security',
                  subtitle: _twoFactor ? 'Two-Factor Alerts ON' : 'Password & 2FA protection',
                  onTap: _openPasswordPage,
                ),
                const Divider(height: 16),
                _sectionHeader('Creator Tools & Monetization'),
                _settingItem(
                  icon: Icons.insights_rounded,
                  iconColor: const Color(0xFF8B5CF6),
                  title: 'Professional Mode & Dashboard',
                  subtitle: _proMode ? 'Active • Followers & Creator Insights' : 'Turn on Creator Dashboard',
                  onTap: _openProfessionalDashboardPage,
                ),
                _settingItem(
                  icon: Icons.account_balance_wallet_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  title: 'Creator Wallet & Earnings',
                  subtitle: '$_diamonds Diamonds • Combined Balance',
                  onTap: _openWalletPage,
                ),
                _settingItem(
                  icon: Icons.credit_card_rounded,
                  iconColor: const Color(0xFF10B981),
                  title: 'Payment & Payout Methods',
                  subtitle: _savedPayment,
                  onTap: _openPaymentPage,
                ),
                _settingItem(
                  icon: Icons.live_tv_rounded,
                  iconColor: const Color(0xFFEF4444),
                  title: 'Live Streaming & 18+ Rules',
                  subtitle: 'Eligibility & community guidelines',
                  onTap: _openLiveRulesPage,
                ),
                const Divider(height: 16),
                _sectionHeader('Preferences & AI Controls'),
                _settingItem(
                  icon: Icons.auto_awesome_rounded,
                  iconColor: const Color(0xFFEC4899),
                  title: 'AI Feed & Auto-Translate',
                  subtitle: _aiTranslate ? 'Auto-Translate ON' : 'Customize AI recommendations',
                  onTap: _openAiFeedPage,
                ),
                _settingItem(
                  icon: Icons.language_rounded,
                  iconColor: const Color(0xFF0EA5E9),
                  title: 'Language',
                  subtitle: _language,
                  onTap: _openLanguagePage,
                ),
                _settingItem(
                  icon: Icons.tune_rounded,
                  iconColor: const Color(0xFF14B8A6),
                  title: 'Screen Time, Notifications & Media',
                  subtitle: 'Data Saver, Alerts & Theme',
                  onTap: _openDigitalWellbeingPage,
                ),
                const Divider(height: 16),
                _sectionHeader('Audience, Safety & Account'),
                _settingItem(
                  icon: Icons.lock_person_rounded,
                  iconColor: const Color(0xFF3B82F6),
                  title: 'Privacy, Profile Lock & Restrictions',
                  subtitle: _profileLocked ? 'Profile Locked' : '$_privacy • $_commentControl',
                  onTap: _openPrivacyControlsPage,
                ),
                _settingItem(
                  icon: Icons.gpp_good_rounded,
                  iconColor: const Color(0xFF22C55E),
                  title: 'Child Safety & Report Center (13+)',
                  subtitle: 'Report abuse & Google Play safety policy',
                  onTap: _openReportSafetyPage,
                ),
                _settingItem(
                  icon: Icons.delete_forever_rounded,
                  iconColor: Colors.red,
                  title: 'Delete Account & Data',
                  subtitle: 'Permanently erase your account',
                  isDanger: true,
                  onTap: _openDeleteAccountPage,
                ),
                _settingItem(
                  icon: Icons.logout_rounded,
                  iconColor: Colors.red,
                  title: 'Log Out',
                  isDanger: true,
                  onTap: () async {
                    await _supabase.auth.signOut();
                    if (!mounted) return;
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const AuthScreen()),
                      (_) => false,
                    );
                  },
                ),
              ],
            ),
    );
  }
}
