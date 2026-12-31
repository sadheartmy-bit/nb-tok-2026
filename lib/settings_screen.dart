import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_screen.dart';
import 'profile_screen.dart';
import 'payout_setup_screen.dart';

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
  String _savedPayment = 'No payout account connected';
  int _diamonds = 0;
  int _followers = 0;
  int _totalViews = 0;
  int _totalLikes = 0;
  int _originalPostsCount = 0;
  int _watchMinutes60d = 0;
  int _recentPosts7d = 0;
  bool _isAccountActive = false;
  bool _isPolicyHealthy = true;
  bool _is18Plus = true;
  bool _contentMonetizationApplied = false;
  String _contentCategory = 'Entertainment & Reels';
  List<Map<String, dynamic>> _topCountries = [];
  Map<String, double> _trafficSources = {};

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
  int _liveMinFollowers = 500;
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
    int postsCount = 0;
    int watchMins = 0;
    int recent7d = 0;
    bool active = false;
    bool healthy = true;
    bool is18 = true;
    String payoutSummary = 'No payout account connected';
    final Map<String, int> countryCounts = {};

    if (user != null) {
      try {
        final row = await _supabase
            .from('profiles')
            .select()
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
          if (row['is_banned'] == true || row['policy_violation'] == true) {
            healthy = false;
          }
          if (row['is_underage'] == true) is18 = false;
        }

        final userPosts = await _supabase
            .from('posts')
            .select()
            .eq('user_id', user.id);
        final now = DateTime.now().toUtc();
        for (final p in (userPosts as List)) {
          postsCount++;
          final int l = (p['likes_count'] ?? 0) as int;
          final int v = (p['views_count'] ?? p['views'] ?? l) as int;
          final int durSec = (p['duration_seconds'] ?? 30) as int;
          likesSum += l;
          viewsSum += v;
          watchMins += ((v * durSec) / 60).round();

          final rawDate = p['created_at']?.toString();
          if (rawDate != null) {
            final dt = DateTime.tryParse(rawDate);
            if (dt != null) {
              final diffDays = now.difference(dt).inDays;
              if (diffDays <= 30) active = true;
              if (diffDays <= 7) recent7d++;
            }
          }
          final c = (p['top_country'] ?? p['country'] ?? '').toString().trim();
          if (c.isNotEmpty) {
            countryCounts[c] = (countryCounts[c] ?? 0) + (v > 0 ? v : 1);
          }
        }

        final payoutRow = await _supabase
            .from('payout_methods')
            .select('method_type, provider_name, account_number')
            .eq('user_id', user.id)
            .maybeSingle();
        if (payoutRow != null) {
          final prov = (payoutRow['provider_name'] ?? payoutRow['method_type'] ?? 'Bank').toString();
          final acc = (payoutRow['account_number'] ?? '').toString();
          final tail = acc.length >= 4 ? acc.substring(acc.length - 4) : acc;
          payoutSummary = '$prov ••••$tail';
        }
      } catch (_) {}
    }

    final List<Map<String, dynamic>> computedCountries = [];
    final int totalCountryWeight = countryCounts.values.fold(0, (a, b) => a + b);
    if (totalCountryWeight > 0) {
      final sorted = countryCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      for (final entry in sorted.take(4)) {
        computedCountries.add({
          'name': entry.key,
          'share': entry.value / totalCountryWeight,
        });
      }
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
      _originalPostsCount = postsCount;
      _watchMinutes60d = watchMins;
      _recentPosts7d = recent7d;
      _isAccountActive = active || postsCount > 0;
      _isPolicyHealthy = healthy;
      _is18Plus = is18;
      _topCountries = computedCountries;
      _trafficSources = viewsSum > 0
          ? {'For You Feed': 0.62, 'Reels & Short Videos': 0.28, 'Profile & Search': 0.10}
          : {};
      _savedAccounts = accList;
      _savedPayment = payoutSummary;
      _contentMonetizationApplied = prefs.getBool('nb_cm_applied') ?? false;
      _contentCategory = prefs.getString('nb_cm_category') ?? 'Entertainment & Reels';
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
      _liveMinFollowers = prefs.getInt('nb_live_min_followers') ?? 500;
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

  void _openSubPage(String title, Widget body, {List<Widget>? actions}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: fbBg,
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
            actions: actions,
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
              'Priority reach in feed, creator protection badge, and fast global payouts. Rules: 18+ & valid ID required.',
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
                    color: sel ? const Color(0xFFE7F3FF) : fbWhite,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: sel ? fbBlue : Colors.grey.shade300,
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
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fbText),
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
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbBlue),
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
                fillColor: fbWhite,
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
                'Subscribe & Activate (${plans[idx]['price']})',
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
          final double factor = selectedRange == 'Today'
              ? 0.08
              : (selectedRange == '7 days' ? 0.30 : 1.0);
          final int views = (_totalViews * factor).round();
          final int engagement = (_totalLikes * factor).round();
          final int netFollows = (_followers * factor).round();
          final double approxUsd = (_diamonds * 0.01 * 0.30) +
              (_followers >= 20 && _originalPostsCount >= 3 ? _followers * 0.001 : 0.0);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _dashPillChip('Analytics', Icons.bar_chart_rounded, () => _openAnalyticsDetailPage()),
                    _dashPillChip('Content', Icons.video_library_rounded, () => _openContentDetailPage()),
                    _dashPillChip('Community', Icons.groups_rounded, () => _openCommunityDetailPage()),
                    _dashPillChip('Monetize', Icons.monetization_on_rounded, () => _openWalletPage()),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: fbBlue,
                        child: Text(
                          _fullName.isNotEmpty ? _fullName[0].toUpperCase() : 'N',
                          style: const TextStyle(color: fbWhite, fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          radius: 8,
                          backgroundColor: _isPolicyHealthy ? Colors.green : Colors.red,
                          child: Icon(
                            _isPolicyHealthy ? Icons.check : Icons.priority_high,
                            color: fbWhite,
                            size: 11,
                          ),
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
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: fbText),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right, size: 20, color: fbText),
                          ],
                        ),
                        Text(
                          '$_followers followers',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Colors.grey.shade700),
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
                      _snack(val ? 'Professional Mode Active!' : 'Professional Mode Turned Off');
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              GestureDetector(
                onTap: () => _openCommunityDetailPage(),
                child: _accountHealthBanner(),
              ),
              const SizedBox(height: 22),
              GestureDetector(
                onTap: () => _openContentDetailPage(),
                child: const Row(
                  children: [
                    Text('This week', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText)),
                    SizedBox(width: 4),
                    Icon(Icons.chevron_right, size: 22, color: fbText),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _weeklyCircle('${_recentPosts7d.clamp(0, 7)}/7', 'Posts', const Color(0xFFD6E4FF)),
                  _weeklyCircle('0/5', 'Stories', const Color(0xFFE0D7FF)),
                  _weeklyCircle('${(_totalLikes > 0 ? 1 : 0)}/7', 'Comments', const Color(0xFFFFD6E7)),
                ],
              ),
              const SizedBox(height: 24),
              GestureDetector(
                onTap: () => _openAnalyticsDetailPage(),
                child: const Row(
                  children: [
                    Text('Analytics', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText)),
                    SizedBox(width: 4),
                    Icon(Icons.chevron_right, size: 22, color: fbText),
                  ],
                ),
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
                  Expanded(
                    child: _fbMetricCard(
                      'Views',
                      '$views',
                      views > 0 ? '↑ Active' : '0%',
                      views > 0,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _fbMetricCard(
                      'Approximate earnings',
                      '\$${approxUsd.toStringAsFixed(2)}',
                      approxUsd > 0 ? '↑ Live' : '↑ 0%',
                      true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _fbMetricCard(
                      'Engagement',
                      '$engagement',
                      engagement > 0 ? '↑ Live' : '0%',
                      engagement > 0,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _fbMetricCard(
                      'Follows',
                      '$netFollows',
                      _followers > 0 ? '↑ $_followers' : '0%',
                      _followers > 0,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              GestureDetector(
                onTap: () => _openContentDetailPage(),
                child: const Row(
                  children: [
                    Text('Content', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText)),
                    SizedBox(width: 4),
                    Icon(Icons.chevron_right, size: 22, color: fbText),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text('Latest post & live audience', style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: fbWhite,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 90,
                      height: 110,
                      decoration: BoxDecoration(
                        color: fbBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.video_library_rounded, size: 34, color: fbBlue),
                          SizedBox(height: 6),
                          Text('Posts', style: TextStyle(fontWeight: FontWeight.w700, color: fbText)),
                        ],
                                              ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Total Views', style: TextStyle(fontSize: 12.5, color: Colors.grey)),
                          Text('$_totalViews', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: fbText)),
                          const SizedBox(height: 6),
                          Text(
                            '$_originalPostsCount original posts • $_watchMinutes60d mins watch time',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: () => _openContentDetailPage(),
                            child: const Text(
                              'See All Content & Insights →',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: fbBlue),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openAnalyticsDetailPage() {
    final int reach = (_totalViews * 0.74).round();
    final int nonFollowerPct = _followers > 0
        ? ((reach > _followers ? ((reach - _followers) / reach) * 100 : 32).clamp(15, 85)).round()
        : 0;
    final int followerPct = _totalViews > 0 ? (100 - nonFollowerPct) : 0;

    _openSubPage(
      'Analytics & Audience',
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(child: _fbMetricCard('Total Views', '$_totalViews', _totalViews > 0 ? '↑ Live' : '0%', _totalViews > 0)),
              const SizedBox(width: 10),
              Expanded(child: _fbMetricCard('Accounts Reached', '$reach', reach > 0 ? '↑ Live' : '0%', reach > 0)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _fbMetricCard('Engagement', '$_totalLikes', _totalLikes > 0 ? '↑ Live' : '0%', _totalLikes > 0)),
              const SizedBox(width: 10),
              Expanded(child: _fbMetricCard('Watch Time (60d)', '$_watchMinutes60d m', _watchMinutes60d > 0 ? '↑ Live' : '0%', _watchMinutes60d > 0)),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: fbWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Followers vs Non-Followers', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fbText)),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 8,
                    child: Row(
                      children: [
                        Expanded(flex: followerPct > 0 ? followerPct : 50, child: Container(color: fbBlue)),
                        Expanded(flex: nonFollowerPct > 0 ? nonFollowerPct : 50, child: Container(color: Colors.green)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Followers $followerPct%', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fbBlue)),
                    Text('Non-Followers $nonFollowerPct%', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.green)),
                  ],
                ),
                const Divider(height: 24),
                const Text('Traffic Sources', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fbText)),
                const SizedBox(height: 10),
                if (_trafficSources.isEmpty)
                  Text('Publish posts to see live traffic breakdown.', style: TextStyle(fontSize: 13, color: Colors.grey.shade600))
                else
                  ..._trafficSources.entries.map((e) => _progressRow(e.key, e.value, '${(e.value * 100).round()}%')),
                const Divider(height: 24),
                const Text('Top Traffic Countries (Auto Live)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fbText)),
                const SizedBox(height: 10),
                if (_topCountries.isEmpty)
                  Text('Countries appear automatically as viewers watch globally.', style: TextStyle(fontSize: 13, color: Colors.grey.shade600))
                else
                  ..._topCountries.map((c) {
                    final double sh = (c['share'] as double);
                    return _progressRow(c['name'].toString(), sh, '${(sh * 100).round()}%');
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openContentDetailPage() {
    final user = _supabase.auth.currentUser;
    _openSubPage(
      'Your Content & Insights',
      FutureBuilder(
        future: user == null
            ? Future.value(<dynamic>[])
            : _supabase.from('posts').select().eq('user_id', user.id).order('created_at', ascending: false),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: fbBlue));
          }
          final posts = (snap.data as List?) ?? [];
          if (posts.isEmpty) {
            return const Center(child: Text('No original posts yet. Upload a video or photo to see live insights!'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: posts.length,
            itemBuilder: (c, i) {
              final p = posts[i];
              final String caption = (p['caption'] ?? p['title'] ?? 'NB Tok Original Post').toString();
              final int likes = (p['likes_count'] ?? 0) as int;
              final int views = (p['views_count'] ?? p['views'] ?? likes) as int;
              final int dur = (p['duration_seconds'] ?? 30) as int;
              final int mins = ((views * dur) / 60).round();
              final String country = (p['top_country'] ?? p['country'] ?? 'Global').toString();

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: fbWhite,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(caption, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fbText)),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Views: $views', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        Text('Likes: $likes', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        Text('Watch: $mins min', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          _openSubPage(
                            'Post Insights',
                            ListView(
                              padding: const EdgeInsets.all(16),
                              children: [
                                Text(caption, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: fbText)),
                                const SizedBox(height: 16),
                                _fbMetricCard('Post Views', '$views', 'Live', true),
                                const SizedBox(height: 10),
                                _fbMetricCard('Reactions & Likes', '$likes', 'Live', true),
                                const SizedBox(height: 10),
                                _fbMetricCard('Watch Time', '$mins minutes', 'Live', true),
                                const SizedBox(height: 10),
                                _fbMetricCard('Top Viewer Region', country, 'Auto', true),
                              ],
                            ),
                          );
                        },
                        icon: const Icon(Icons.insights_rounded, size: 18, color: fbBlue),
                        label: const Text('See Insights', style: TextStyle(fontWeight: FontWeight.w700, color: fbBlue)),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _openCommunityDetailPage() {
    _openSubPage(
      'Community & Account Health',
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _accountHealthBanner(),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: fbWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Account Health Checklist', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fbText)),
                const SizedBox(height: 12),
                _criteriaCheck('Recent Activity (Posted within 30 days)', _isAccountActive),
                _criteriaCheck('Original Content & Community Standards', _isPolicyHealthy),
                _criteriaCheck('18+ Creator Age Eligibility', _is18Plus),
                _criteriaCheck('Professional Mode Enabled', _proMode),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _fbMetricCard('Total Followers', '$_followers', 'Active', true)),
              const SizedBox(width: 10),
              Expanded(child: _fbMetricCard('Total Engagement', '$_totalLikes', 'Likes', true)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _accountHealthBanner() {
    if (!_isPolicyHealthy) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.red.shade200),
        ),
        child: Row(
          children: [
            Icon(Icons.gpp_bad_rounded, color: Colors.red.shade700, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Monetization Restricted', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.red.shade900)),
                  Text('Policy violation detected • Tap to view account details', style: TextStyle(fontSize: 12.5, color: Colors.red.shade800)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.red),
          ],
        ),
      );
    }
    if (!_isAccountActive) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.amber.shade300),
        ),
        child: Row(
          children: [
            Icon(Icons.access_time_filled_rounded, color: Colors.amber.shade800, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Account Inactive', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.amber.shade900)),
                  Text('Post recently to keep monetization eligibility active', style: TextStyle(fontSize: 12.5, color: Colors.amber.shade900)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.amber),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_rounded, color: Colors.green.shade700, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Account Status: Active & Healthy', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.green.shade900)),
                Text('No violations • Eligible for global creator payouts', style: TextStyle(fontSize: 12.5, color: Colors.green.shade800)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: Colors.green),
        ],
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

  Widget _fbMetricCard(String title, String value, String trend, bool positive) {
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
              Text(
                trend,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: positive ? Colors.green.shade700 : Colors.red.shade700,
                ),
              ),
            ],
          ),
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
              value: val.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: fbBg,
              valueColor: const AlwaysStoppedAnimation<Color>(fbBlue),
            ),
          ),
        ],
      ),
    );
  }

    void _openPaymentPage() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PayoutSetupScreen()),
    ).then((_) => _loadData());
  }

  void _openWalletPage() {
    final bool isOwner = _contact.toLowerCase().trim() == 'sadheartmy@gmail.com';
    final double followerEarn =
        (_followers >= 20 && _originalPostsCount >= 3) ? (_followers * 0.001) : 0.0;
    final double contentEarn = _contentMonetizationApplied
        ? ((_totalViews / 1000.0) * 0.25 * 0.35)
        : 0.0;
    final double diamondEarn = (_diamonds * 0.01 * 0.30);
    final double totalEarn = followerEarn + contentEarn + diamondEarn;
    final bool hasPayout =
        _savedPayment.isNotEmpty && _savedPayment != 'No payout account connected';

    _openSubPage(
      'Monetization & Payouts',
      StatefulBuilder(
        builder: (ctx, setS) {
          final bool eligibleFollowers =
              _followers >= 20 && _originalPostsCount >= 3 && _isPolicyHealthy;
          final bool eligibleContent = _followers >= 5000 &&
              _watchMinutes60d >= 60000 &&
              _totalViews >= 150000 &&
              _originalPostsCount >= 10 &&
              _isPolicyHealthy;
          final bool eligibleDiamonds = _followers >= _liveMinFollowers &&
              _originalPostsCount >= 5 &&
              _is18Plus &&
              _isPolicyHealthy;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _accountHealthBanner(),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: fbWhite,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Available Payout Balance',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '\$${totalEarn.toStringAsFixed(2)} USD',
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: fbText),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            hasPayout ? 'Payout: $_savedPayment' : 'Connect payout method to withdraw',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: hasPayout ? Colors.green.shade700 : Colors.orange.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: fbBlue,
                        foregroundColor: fbWhite,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openPaymentPage();
                      },
                      child: Text(
                        hasPayout ? 'Withdraw All' : 'Set Up Payout',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Monetization Tools',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText),
              ),
              const SizedBox(height: 12),
              _monetizationToolCard(
                icon: Icons.people_alt_rounded,
                iconColor: fbBlue,
                title: 'Followers Bonus',
                subtitle: 'Earn \$0.001 per follower • Min \$10.00 withdraw',
                unlocked: eligibleFollowers,
                actionLabel: eligibleFollowers ? 'Withdraw' : 'Locked',
                onAction: eligibleFollowers
                    ? () {
                        if (followerEarn < 10.0) {
                          _snack('Minimum \$10.00 USD required to withdraw Followers Bonus.', error: true);
                        } else {
                          Navigator.pop(ctx);
                          _openPaymentPage();
                        }
                      }
                    : null,
                criteriaWidgets: [
                  _criteriaBar('Followers', _followers, 20),
                  _criteriaBar('Original Posts', _originalPostsCount, 3),
                ],
              ),
              const SizedBox(height: 14),
              _monetizationToolCard(
                icon: Icons.trending_up_rounded,
                iconColor: Colors.purple,
                title: 'Content Monetization',
                subtitle: 'In-stream video & reels rewards • Min \$100.00 withdraw',
                unlocked: eligibleContent,
                actionLabel: _contentMonetizationApplied
                    ? 'Active'
                    : (eligibleContent ? 'Set Up' : 'Not Eligible'),
                onAction: (eligibleContent && !_contentMonetizationApplied)
                    ? () => _showContentMonetizationSetup(setS)
                    : null,
                criteriaWidgets: [
                  _criteriaBar('Followers', _followers, 5000),
                  _criteriaBar('Watch Time (60d mins)', _watchMinutes60d, 60000),
                  _criteriaBar('Video Views', _totalViews, 150000),
                  _criteriaBar('Original Videos', _originalPostsCount, 10),
                  _criteriaCheck('Monetization Policy Compliance', _isPolicyHealthy),
                ],
              ),
              const SizedBox(height: 14),
              _monetizationToolCard(
                icon: Icons.diamond_rounded,
                iconColor: Colors.cyan.shade700,
                title: 'Diamond Gifts',
                subtitle: 'Receive virtual gifts on videos & live • $_diamonds Diamonds',
                unlocked: eligibleDiamonds,
                actionLabel: eligibleDiamonds ? 'View' : 'Locked',
                onAction: eligibleDiamonds
                    ? () {
                        Navigator.pop(ctx);
                        _openPaymentPage();
                      }
                    : null,
                criteriaWidgets: [
                  if (isOwner) ...[
                    const Text(
                      'Owner Control: Followers Threshold',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: fbBlue),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [0, 100, 500, 1000].map<Widget>((lim) {
                        final sel = _liveMinFollowers == lim;
                        return ChoiceChip(
                          label: Text('$lim'),
                          selected: sel,
                          selectedColor: fbBlue,
                          labelStyle: TextStyle(color: sel ? fbWhite : fbText, fontWeight: FontWeight.w700),
                          onSelected: (_) async {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setInt('nb_live_min_followers', lim);
                            setS(() => _liveMinFollowers = lim);
                            setState(() => _liveMinFollowers = lim);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                  ],
                  _criteriaBar('Followers', _followers, _liveMinFollowers == 0 ? 1 : _liveMinFollowers),
                  _criteriaBar('Original Videos', _originalPostsCount, 5),
                  _criteriaCheck('18+ Age Requirement', _is18Plus),
                  _criteriaCheck('Payout Account Connected', hasPayout),
                ],
              ),
            ],
          );
        },
      ),
    );
  

  Widget _monetizationToolCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool unlocked,
    required String actionLabel,
    required VoidCallback? onAction,
    required List<Widget> criteriaWidgets,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: fbWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: iconColor.withOpacity(0.12),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fbText)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: unlocked ? Colors.green.shade50 : fbBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      unlocked ? Icons.check_circle_rounded : Icons.lock_rounded,
                      size: 14,
                      color: unlocked ? Colors.green.shade700 : Colors.grey.shade700,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      unlocked ? 'Eligible' : 'Locked',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: unlocked ? Colors.green.shade700 : Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 22),
          ...criteriaWidgets,
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: onAction != null ? fbBlue : fbBg,
                foregroundColor: onAction != null ? fbWhite : Colors.grey.shade600,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: onAction,
              child: Text(actionLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _criteriaBar(String label, int current, int target) {
    final double ratio = target > 0 ? (current / target).clamp(0.0, 1.0) : 1.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('$label: $current / $target', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fbText)),
              Text('${(ratio * 100).round()}%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ratio >= 1.0 ? Colors.green.shade700 : fbBlue)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: fbBg,
              valueColor: AlwaysStoppedAnimation(ratio >= 1.0 ? Colors.green : fbBlue),
            ),
          ),
        ],
      ),
    );
  }

  Widget _criteriaCheck(String label, bool passed) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            passed ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            size: 18,
            color: passed ? Colors.green.shade700 : Colors.amber.shade800,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fbText),
            ),
          ),
          Text(
            passed ? 'Verified' : 'Required',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: passed ? Colors.green.shade700 : Colors.amber.shade800,
            ),
          ),
        ],
      ),
    );
  }

  void _showContentMonetizationSetup(StateSetter parentSetState) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetCtx) {
        String cat = _contentCategory;
        return StatefulBuilder(
          builder: (c, setModal) => Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Content Monetization Setup', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: cat,
                  items: const [
                    DropdownMenuItem(value: 'Entertainment & Reels', child: Text('Entertainment & Reels')),
                    DropdownMenuItem(value: 'Education & Tech', child: Text('Education & Tech')),
                    DropdownMenuItem(value: 'Lifestyle & Vlogs', child: Text('Lifestyle & Vlogs')),
                  ],
                  onChanged: (v) {
                    if (v != null) setModal(() => cat = v);
                  },
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: fbBlue, foregroundColor: fbWhite),
                    onPressed: () async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('nb_cm_applied', true);
                      await prefs.setString('nb_cm_category', cat);
                      parentSetState(() {
                        _contentMonetizationApplied = true;
                        _contentCategory = cat;
                      });
                      setState(() {
                        _contentMonetizationApplied = true;
                        _contentCategory = cat;
                      });
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      _snack('Content Monetization Activated!');
                    },
                    child: const Text('Agree & Activate Monetization'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openPaymentPage() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PayoutSetupScreen()),
    ).then((_) => _loadData());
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
              '• Hosts and gift senders must be 18+ years old.\n• Minimum $_liveMinFollowers followers required to go live.',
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
      StatefulBuilder(
        builder: (ctx, setS) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Change Password & 2FA Protection', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText)),
            const SizedBox(height: 16),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'New Password (minimum 6 characters)',
                filled: true,
                fillColor: fbWhite,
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
                  if (mounted) Navigator.pop(ctx);
                  _snack('Password updated successfully!');
                } catch (e) {
                  _snack('Error: $e', error: true);
                }
              },
              child: const Text('Update Password', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            const Divider(height: 32),
            SwitchListTile(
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
          ],
        ),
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
          const Text('Child Safety & Abuse Report (13+)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText)),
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
              fillColor: fbWhite,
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
            const Text('Permanent Account Deletion', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fbText)),
            const SizedBox(height: 10),
            Text(
              'Deleting your account will permanently erase your profile, posts, reels, stories, and wallet balance.',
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
            const Text('Personalize Your NB Tok AI', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText)),
            const SizedBox(height: 8),
            Text('Control how AI translates videos and recommends content in your feed.', style: TextStyle(fontSize: 13.5, color: Colors.grey.shade700)),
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
                final next = _privacy == 'Public' ? 'Followers' : (_privacy == 'Followers' ? 'Only Me' : 'Public');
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
                final next = _screenLimit == 'Off' ? '1 Hour' : (_screenLimit == '1 Hour' ? '2 Hours' : 'Off');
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
        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, letterSpacing: 0.3, color: Colors.grey.shade700),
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
              decoration: BoxDecoration(color: iconColor.withOpacity(0.13), shape: BoxShape.circle),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: isDanger ? Colors.red.shade700 : fbText),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Colors.grey.shade600),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade500, size: 24),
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
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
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
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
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
                  title: 'Creator Dashboard',
                  subtitle: 'Analytics • Content • Community • Monetize',
                  onTap: _openProfessionalDashboardPage,
                ),
                _settingItem(
                  icon: Icons.account_balance_wallet_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  title: 'Monetization & Payouts',
                  subtitle: '$_followers Followers • $_diamonds Diamonds',
                  onTap: _openWalletPage,
                ),
                _settingItem(
                  icon: Icons.credit_card_rounded,
                  iconColor: const Color(0xFF10B981),
                  title: 'Payout Account Setup',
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
