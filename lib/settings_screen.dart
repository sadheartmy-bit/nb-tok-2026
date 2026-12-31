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
  bool _isAccountActive = false;
  bool _isPolicyHealthy = true;
  bool _is18Plus = true;
  bool _contentMonetizationApplied = false;
  List<Map<String, dynamic>> _topCountries = [];
  bool _isVerified = false;
  bool _profileLocked = false;
  String _privacy = 'Public';
  String _language = 'English';
  int _liveMinFollowers = 500;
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
    int diamonds = 0, followers = 0, viewsSum = 0, likesSum = 0, postsCount = 0, watchMins = 0;
    bool active = false, healthy = true, is18 = true;
    String payoutSummary = 'No payout account connected';
    final Map<String, int> countryCounts = {};

    if (user != null) {
      try {
        final row = await _supabase.from('profiles').select().eq('id', user.id).maybeSingle();
        if (row != null) {
          if ((row['full_name'] ?? '').toString().isNotEmpty) name = row['full_name'].toString();
          if ((row['email'] ?? '').toString().isNotEmpty) contact = row['email'].toString();
          diamonds = (row['diamonds'] ?? 0) as int;
          followers = (row['followers_count'] ?? 0) as int;
          if (row['is_banned'] == true || row['policy_violation'] == true) healthy = false;
          if (row['is_underage'] == true) is18 = false;
        }
        final userPosts = await _supabase.from('posts').select().eq('user_id', user.id);
        final now = DateTime.now().toUtc();
        for (final p in (userPosts as List)) {
          postsCount++;
          final int l = (p['likes_count'] ?? 0) as int;
          final int v = (p['views_count'] ?? p['views'] ?? l) as int;
          final int durSec = (p['duration_seconds'] ?? 30) as int;
          likesSum += l;
          viewsSum += v;
          watchMins += ((v * durSec) / 60).round();
          final dt = DateTime.tryParse(p['created_at']?.toString() ?? '');
          if (dt != null && now.difference(dt).inDays <= 30) active = true;
          final c = (p['top_country'] ?? p['country'] ?? '').toString().trim();
          if (c.isNotEmpty) countryCounts[c] = (countryCounts[c] ?? 0) + (v > 0 ? v : 1);
        }
        final payoutRow = await _supabase.from('payout_methods').select('provider_name, account_number').eq('user_id', user.id).maybeSingle();
        if (payoutRow != null) {
          final acc = (payoutRow['account_number'] ?? '').toString();
          final tail = acc.length >= 4 ? acc.substring(acc.length - 4) : acc;
          payoutSummary = '${payoutRow['provider_name'] ?? 'Bank'} ••••$tail';
        }
      } catch (_) {}
    }

    final List<Map<String, dynamic>> computedCountries = [];
    final int totalCountryWeight = countryCounts.values.fold(0, (a, b) => a + b);
    if (totalCountryWeight > 0) {
      final sorted = countryCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      for (final entry in sorted.take(4)) {
        computedCountries.add({'name': entry.key, 'share': entry.value / totalCountryWeight});
      }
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
      _isAccountActive = active || postsCount > 0;
      _isPolicyHealthy = healthy;
      _is18Plus = is18;
      _topCountries = computedCountries;
      _savedPayment = payoutSummary;
      _contentMonetizationApplied = prefs.getBool('nb_cm_applied') ?? false;
      _isVerified = prefs.getBool('nb_is_verified') ?? false;
      _profileLocked = prefs.getBool('nb_profile_locked') ?? false;
      _privacy = prefs.getString('nb_post_privacy') ?? 'Public';
      _language = prefs.getString('nb_language') ?? 'English';
      _liveMinFollowers = prefs.getInt('nb_live_min_followers') ?? 500;
      _loading = false;
    });
  }
  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: error ? Colors.red.shade700 : fbBlue),
    );
  }

  void _openSubPage(String title, Widget body) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: fbBg,
          appBar: AppBar(
            backgroundColor: fbWhite,
            elevation: 0.5,
            foregroundColor: fbText,
            title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText)),
          ),
          body: body,
        ),
      ),
    );
  }

  void _openPaymentPage() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PayoutSetupScreen()),
    ).then((_) => _loadData());
  }

  void _openProfessionalDashboardPage() {
    String selectedRange = '30 days';
    _openSubPage(
      'Creator Dashboard',
      StatefulBuilder(
        builder: (ctx, setS) {
          final double factor = selectedRange == 'Today' ? 0.08 : (selectedRange == '7 days' ? 0.30 : 1.0);
          final int views = (_totalViews * factor).round();
          final int reach = (views * 0.74).round();
          final int engagement = (_totalLikes * factor).round();
          final int netFollows = (_followers * factor).round();
          final double followerEarn = _followers > 20 ? ((_followers - 20) * 0.001) : 0.0;
          final double approxUsd = followerEarn + (_diamonds * 0.01 * 0.30);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _pillChip('Analytics', Icons.bar_chart_rounded, _openAnalyticsPage),
                    _pillChip('Content', Icons.video_library_rounded, _openContentPage),
                    _pillChip('Community', Icons.groups_rounded, _openCommunityPage),
                    _pillChip('Monetize', Icons.monetization_on_rounded, _openWalletPage),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _accountHealthBanner(),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Analytics', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fbText)),
                  Row(
                    children: ['30 days', '7 days', 'Today'].map((r) {
                      final bool sel = selectedRange == r;
                      return GestureDetector(
                        onTap: () => setS(() => selectedRange = r),
                        child: Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: sel ? const Color(0xFFE7F3FF) : fbWhite,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            r,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: sel ? fbBlue : fbText),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _metricCard('Views', '$views', views > 0 ? '↑ Live' : '0%')),
                  const SizedBox(width: 10),
                  Expanded(child: _metricCard('Earnings', '\$${approxUsd.toStringAsFixed(2)}', '↑ Net')),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _metricCard('Engagement', '$engagement', engagement > 0 ? '↑ Live' : '0%')),
                  const SizedBox(width: 10),
                  Expanded(child: _metricCard('Reach', '$reach', '$netFollows follows')),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: fbBlue,
                    foregroundColor: fbWhite,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openWalletPage();
                  },
                  icon: const Icon(Icons.monetization_on_rounded),
                  label: const Text('Open Monetization & Payouts', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _pillChip(String label, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(color: const Color(0xFFE4E6EB), borderRadius: BorderRadius.circular(20)),
        child: Row(
          children: [
            Icon(icon, size: 17, color: fbText),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: fbText)),
          ],
        ),
      ),
    );
  }

  void _openAnalyticsPage() {
    _openSubPage(
      'Analytics & Top Countries',
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _metricCard('Total Views', '$_totalViews', '$_watchMinutes60d mins watch time'),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: fbWhite, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Top Traffic Countries (Auto Live)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fbText)),
                const SizedBox(height: 12),
                if (_topCountries.isEmpty)
                  const Text('Countries appear automatically as viewers watch globally.')
                else
                  ..._topCountries.map((c) => _barRow(c['name'].toString(), c['share'] as double, '${((c['share'] as double) * 100).round()}%')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openContentPage() {
    _openSubPage(
      'Content Performance',
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _metricCard('Original Videos & Posts', '$_originalPostsCount', '$_totalViews total views'),
          const SizedBox(height: 12),
          _metricCard('60-Day Watch Time', '$_watchMinutes60d mins', '$_totalLikes total reactions'),
        ],
      ),
    );
  }

  void _openCommunityPage() {
    _openSubPage(
      'Community & Account Health',
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _accountHealthBanner(),
          const SizedBox(height: 16),
          _checkRow('Active within last 30 days', _isAccountActive),
          _checkRow('Policy & Community Standards Compliant', _isPolicyHealthy),
          _checkRow('18+ Age Eligibility Verified', _is18Plus),
        ],
      ),
    );
  }
  Widget _accountHealthBanner() {
    final Color c = !_isPolicyHealthy ? Colors.red : (!_isAccountActive ? Colors.amber.shade800 : Colors.green);
    final String t = !_isPolicyHealthy ? 'Monetization Restricted' : (!_isAccountActive ? 'Account Inactive' : 'Account Status: Active & Healthy');
    final String s = !_isPolicyHealthy ? 'Policy violation detected' : (!_isAccountActive ? 'Post recently to keep tools active' : 'No violations • Eligible for global payouts');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.withOpacity(0.4)),
      ),
      child: Row(
        children: [
          Icon(_isPolicyHealthy ? Icons.verified_user_rounded : Icons.gpp_bad_rounded, color: c, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c)),
                Text(s, style: TextStyle(fontSize: 12.5, color: c)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCard(String title, String val, String sub) {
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
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(val, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fbText)),
              Text(sub, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.green.shade700)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _barRow(String label, double ratio, String pct) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(pct, style: const TextStyle(fontWeight: FontWeight.w800, color: fbBlue)),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: fbBg,
            valueColor: const AlwaysStoppedAnimation(fbBlue),
          ),
        ],
      ),
    );
  }

  Widget _checkRow(String label, bool ok) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.warning_amber_rounded, size: 18, color: ok ? Colors.green.shade700 : Colors.amber.shade800),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
          Text(ok ? 'Verified' : 'Required', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ok ? Colors.green.shade700 : Colors.amber.shade800)),
        ],
      ),
    );
  }

  void _openWalletPage() {
    final bool isOwner = _contact.toLowerCase().trim() == 'sadheartmy@gmail.com';
    final double followerEarn = (_followers > 20 && _originalPostsCount >= 3) ? ((_followers - 20) * 0.001) : 0.0;
    final double contentEarn = _contentMonetizationApplied ? ((_totalViews / 1000.0) * 0.25 * 0.35) : 0.0;
    final double diamondEarn = _diamonds * 0.01 * 0.30;
    final double totalEarn = followerEarn + contentEarn + diamondEarn;
    final bool hasPayout = _savedPayment.isNotEmpty && _savedPayment != 'No payout account connected';

    _openSubPage(
      'Monetization & Payouts',
      StatefulBuilder(
        builder: (ctx, setS) {
          final bool elF = _followers > 20 && _originalPostsCount >= 3 && _isPolicyHealthy;
          final bool elC = _followers >= 5000 && _watchMinutes60d >= 60000 && _totalViews >= 150000 && _originalPostsCount >= 10 && _isPolicyHealthy;
          final bool elD = _followers >= _liveMinFollowers && _originalPostsCount >= 5 && _is18Plus && _isPolicyHealthy;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _accountHealthBanner(),
              const SizedBox(height: 14),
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
                          Text('Available Balance', style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                          Text('\$${totalEarn.toStringAsFixed(2)} USD', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: fbText)),
                          Text(_savedPayment, style: TextStyle(fontSize: 12, color: hasPayout ? Colors.green.shade700 : Colors.orange.shade800)),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: fbBlue, foregroundColor: fbWhite),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openPaymentPage();
                      },
                      child: Text(hasPayout ? 'Withdraw All' : 'Set Up'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _toolCard(
                Icons.people_alt_rounded,
                fbBlue,
                'Followers Bonus',
                'Unlocks after 20 followers • Min \$10.00 withdraw',
                elF,
                elF ? 'Withdraw' : 'Locked',
                elF
                    ? () {
                        if (followerEarn < 10.0) {
                          _snack('Minimum \$10.00 USD required.', error: true);
                        } else {
                          Navigator.pop(ctx);
                          _openPaymentPage();
                        }
                      }
                    : null,
                [
                  _barRow('Followers', _followers / 20, '$_followers / 20'),
                  _barRow('Original Posts', _originalPostsCount / 3, '$_originalPostsCount / 3'),
                ],
              ),
              const SizedBox(height: 12),
              _toolCard(
                Icons.trending_up_rounded,
                Colors.purple,
                'Content Monetization',
                'In-stream video & reels rewards • Min \$100.00 withdraw',
                elC,
                _contentMonetizationApplied ? 'Active' : (elC ? 'Set Up' : 'Locked'),
                (elC && !_contentMonetizationApplied)
                    ? () async {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool('nb_cm_applied', true);
                        setS(() => _contentMonetizationApplied = true);
                        setState(() => _contentMonetizationApplied = true);
                        _snack('Content Monetization Activated!');
                      }
                    : null,
                [
                  _barRow('Followers', _followers / 5000, '$_followers / 5000'),
                  _barRow('Watch Time (60d)', _watchMinutes60d / 60000, '$_watchMinutes60d / 60000m'),
                  _barRow('Views', _totalViews / 150000, '$_totalViews / 150000'),
                  _barRow('Original Videos', _originalPostsCount / 10, '$_originalPostsCount / 10'),
                  _checkRow('Policy Compliance', _isPolicyHealthy),
                ],
              ),
              const SizedBox(height: 12),
              _toolCard(
                Icons.diamond_rounded,
                Colors.cyan.shade700,
                'Diamond Gifts',
                'Receive virtual gifts • $_diamonds Diamonds',
                elD,
                elD ? 'Withdraw' : 'Locked',
                elD
                    ? () {
                        Navigator.pop(ctx);
                        _openPaymentPage();
                      }
                    : null,
                [
                  if (isOwner)
                    Wrap(
                      spacing: 8,
                      children: [0, 100, 500, 1000].map<Widget>((lim) {
                        return ChoiceChip(
                          label: Text('$lim'),
                          selected: _liveMinFollowers == lim,
                          onSelected: (_) async {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setInt('nb_live_min_followers', lim);
                            setS(() => _liveMinFollowers = lim);
                            setState(() => _liveMinFollowers = lim);
                          },
                        );
                      }).toList(),
                    ),
                  _barRow('Followers', _followers / (_liveMinFollowers == 0 ? 1 : _liveMinFollowers), '$_followers / $_liveMinFollowers'),
                  _barRow('Original Videos', _originalPostsCount / 5, '$_originalPostsCount / 5'),
                  _checkRow('18+ Age Rule', _is18Plus),
                  _checkRow('Payout Connected', hasPayout),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _toolCard(IconData icon, Color c, String title, String sub, bool ok, String btn, VoidCallback? onTap, List<Widget> items) {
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
          Row(
            children: [
              CircleAvatar(backgroundColor: c.withOpacity(0.12), child: Icon(icon, color: c)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    Text(sub, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                  ],
                ),
              ),
              Icon(ok ? Icons.check_circle : Icons.lock, color: ok ? Colors.green : Colors.grey, size: 18),
            ],
          ),
          const Divider(height: 20),
          ...items,
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: onTap != null ? fbBlue : fbBg, foregroundColor: onTap != null ? fbWhite : Colors.grey),
              onPressed: onTap,
              child: Text(btn),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(IconData icon, Color c, String title, String sub, VoidCallback onTap) {
    if (_searchQuery.isNotEmpty && !title.toLowerCase().contains(_searchQuery.toLowerCase())) return const SizedBox.shrink();
    return ListTile(
      leading: CircleAvatar(backgroundColor: c.withOpacity(0.12), child: Icon(icon, color: c)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: fbText)),
      subtitle: Text(sub, style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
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
        title: const Text('Settings & Privacy', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: fbBlue))
          : ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'Search settings',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: fbBg,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                _tile(Icons.insights_rounded, Colors.purple, 'Creator Dashboard', 'Analytics • Content • Community • Monetize', _openProfessionalDashboardPage),
                _tile(Icons.account_balance_wallet_rounded, Colors.amber.shade800, 'Monetization & Payouts', '$_followers Followers • $_diamonds Diamonds', _openWalletPage),
                _tile(Icons.credit_card_rounded, Colors.green, 'Payout Account Setup', _savedPayment, _openPaymentPage),
                _tile(Icons.person_rounded, Colors.teal, 'Profile & Personal Details', '$_fullName • $_contact', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()))),
                _tile(Icons.verified_rounded, fbBlue, 'NB Tok Verified', _isVerified ? 'Active Blue Tick' : 'Apply for Blue Tick', () => _snack('Official verification active in Play Store release.')),
                _tile(Icons.lock_person_rounded, Colors.indigo, 'Privacy & Profile Lock', _profileLocked ? 'Profile Locked' : _privacy, () async {
                  final prefs = await SharedPreferences.getInstance();
                  setState(() => _profileLocked = !_profileLocked);
                  await prefs.setBool('nb_profile_locked', _profileLocked);
                  _snack(_profileLocked ? 'Profile Locked' : 'Profile Unlocked');
                }),
                _tile(Icons.language_rounded, Colors.lightBlue, 'App Language', _language, () async {
                  final next = _language == 'English' ? 'Nepali' : 'English';
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('nb_language', next);
                  setState(() => _language = next);
                }),
                _tile(Icons.logout_rounded, Colors.red, 'Log Out', 'Sign out from this device', () async {
                  await _supabase.auth.signOut();
                  if (!mounted) return;
                  Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const AuthScreen()), (_) => false);
                }),
              ],
            ),
    );
  }
}
