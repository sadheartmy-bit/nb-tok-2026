import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'studio_screen.dart';
import 'social_screen.dart';
import 'settings_screen.dart';
import 'music_picker_sheet.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _supabase = Supabase.instance.client;
  final _picker = ImagePicker();

  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _myPosts = [];
  List<Map<String, dynamic>> _followersList = [];
  List<Map<String, dynamic>> _followingList = [];
  String _selectedSubTab = 'All';
  String _songNote = 'Share a song...';
  bool _isLoading = true;

  bool _isProMode = false;
  bool _isVerified = false;
  double _walletBalance = 0.0;

  String? get _userId => _supabase.auth.currentUser?.id;
  String? get _userEmail => _supabase.auth.currentUser?.email;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  double _calculateFollowerBalance(int followers) {
    if (followers < 20) return 0.0;
    return (followers - 20) * 0.001;
  }

  Future<void> _loadProfileData() async {
    final prefs = await SharedPreferences.getInstance();
    if (_userId == null) return;
    setState(() => _isLoading = true);
    try {
      final profRes = await _supabase
          .from('profiles')
          .select()
          .eq('id', _userId!)
          .maybeSingle();

      final postsRes = await _supabase
          .from('posts')
          .select()
          .eq('user_id', _userId!)
          .order('created_at', ascending: false);

      final followersRes = await _supabase
          .from('friendships')
          .select()
          .eq('receiver_email', _userEmail ?? '');

      final followingRes = await _supabase
          .from('friendships')
          .select()
          .eq('sender_email', _userEmail ?? '');

      final fList = List<Map<String, dynamic>>.from(followersRes);
      final followerCount = fList.length;

      bool proEnabled = (profRes?['is_professional_mode'] ?? false) == true;
      bool proNotified = (profRes?['pro_unlock_notified'] ?? false) == true;

      final savedBalance =
          double.tryParse((profRes?['balance'] ?? 0).toString()) ?? 0.0;
      final calculatedFollowerBal = _calculateFollowerBalance(followerCount);
      final effectiveBalance =
          calculatedFollowerBal > savedBalance ? calculatedFollowerBal : savedBalance;

      if (followerCount >= 20 && !proEnabled) {
        proEnabled = true;
        await _supabase.from('profiles').upsert({
          'id': _userId!,
          'email': _userEmail,
          'is_professional_mode': true,
          'balance': effectiveBalance,
        });
      } else if (followerCount >= 20 && effectiveBalance > savedBalance) {
        await _supabase.from('profiles').upsert({
          'id': _userId!,
          'email': _userEmail,
          'balance': effectiveBalance,
        });
      }

      final bool isOwner =
          (_userEmail?.toLowerCase().trim() == 'sadheartmy@gmail.com');
      final String? expiryStr = prefs.getString('nb_verified_until');
      bool verifiedActive = isOwner || (profRes?['is_verified'] == true);
      if (!isOwner && expiryStr != null && expiryStr.isNotEmpty) {
        final expiryDt = DateTime.tryParse(expiryStr);
        if (expiryDt != null && DateTime.now().isBefore(expiryDt)) {
          verifiedActive = true;
        } else {
          verifiedActive = false;
          await prefs.setBool('nb_is_verified', false);
        }
      }

      if (mounted) {
        setState(() {
          _profile = profRes;
          _myPosts = List<Map<String, dynamic>>.from(postsRes);
          _followersList = fList;
          _followingList = List<Map<String, dynamic>>.from(followingRes);
          _isProMode = proEnabled;
          _isVerified = verifiedActive;
          _walletBalance = effectiveBalance;
          _isLoading = false;
        });
      }

      if (followerCount >= 20 && !proNotified) {
        await _supabase.from('profiles').upsert({
          'id': _userId!,
          'email': _userEmail,
          'pro_unlock_notified': true,
        });
        if (mounted) _showProUnlockedDialog();
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }
  void _showProUnlockedDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.verified, color: Color(0xFF1877F2), size: 28),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Professional Mode On',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: const Text(
          'Congratulations! You have reached 20 followers on NB Tok Global. Your Professional Mode is now ON automatically!',
          style: TextStyle(fontSize: 15, height: 1.4),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1877F2),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _openCreatorDashboardSheet();
            },
            child: const Text('Open Dashboard'),
          ),
        ],
      ),
    );
  }

  Future<void> _uploadProfileImage({required bool isCover}) async {
    if (_userId == null) return;
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked == null) return;

    final file = File(picked.path);
    final ext = picked.path.split('.').last;
    final fileName =
        '${isCover ? 'cover' : 'avatar'}_${_userId}_${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _supabase.storage.from('post_images').upload(fileName, file);
    final url = _supabase.storage.from('post_images').getPublicUrl(fileName);

    await _supabase.from('profiles').upsert({
      'id': _userId!,
      'email': _userEmail,
      isCover ? 'cover_url' : 'avatar_url': url,
    });
    _loadProfileData();
  }

  Future<void> _pickNoteSong() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MusicPickerSheet(
        isDarkMode: false,
        onSelectMusic: (MusicTrackItem track) {
          if (mounted) {
            setState(() {
              _songNote = '🎵 ${track.title}';
            });
          }
        },
      ),
    );
  }

  void _openProfileMenuSheet() {
    final count = _followersList.length;
    final unlocked = count >= 20;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Text(
                  'Profile Settings',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              const Divider(height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const CircleAvatar(
                  backgroundColor: Color(0xFFE7F3FF),
                  child: Icon(Icons.work_outline, color: Color(0xFF1877F2)),
                ),
                title: const Text(
                  'Professional Mode',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                subtitle: Text(
                  unlocked
                      ? 'Active • Eligible for Follower Balance'
                      : 'Reach 20 followers to unlock ($count/20)',
                  style: TextStyle(
                    color: unlocked ? Colors.green.shade700 : Colors.black54,
                  ),
                ),
                value: _isProMode,
                activeColor: const Color(0xFF1877F2),
                onChanged: (val) async {
                  if (!unlocked) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'You need ${20 - count} more followers to unlock Professional Mode.',
                        ),
                      ),
                    );
                    return;
                  }
                  setModalState(() => _isProMode = val);
                  setState(() => _isProMode = val);
                  if (_userId != null) {
                    await _supabase.from('profiles').upsert({
                      'id': _userId!,
                      'email': _userEmail,
                      'is_professional_mode': val,
                    });
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFF0F2F5),
                  child: Icon(Icons.bar_chart_rounded, color: Colors.black87),
                ),
                title: const Text('Creator Dashboard & Tools'),
                subtitle: const Text('View Followers Balance & earnings'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openCreatorDashboardSheet();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFF0F2F5),
                  child: Icon(Icons.settings, color: Colors.black87),
                ),
                title: const Text('Account & App Settings'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openSettingsScreen();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
  void _openCreatorDashboardSheet() {
    final count = _followersList.length;
    if (!_isProMode || count < 20) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Creator Tools Locked'),
          content: const Text(
            'Professional Mode unlocks automatically when you reach 20 followers. You will earn balance as your followers grow!',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.insights_rounded,
                    color: Color(0xFF1877F2), size: 26),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Creator Tools & Dashboard',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'PRO ON',
                    style: TextStyle(
                      color: Colors.green.shade700,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE7F3FF),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Followers',
                          style: TextStyle(
                            color: Color(0xFF65676B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$count',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1877F2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Followers Balance',
                          style: TextStyle(
                            color: Color(0xFF65676B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '\$${_walletBalance.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Creator Tools',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE7F3FF),
                child: Icon(Icons.monetization_on, color: Color(0xFF1877F2)),
              ),
              title: const Text(
                'Monetization & Payouts',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text('Track views, watch time & withdrawal'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFF0F2F5),
                child: Icon(Icons.video_library, color: Colors.black87),
              ),
              title: const Text(
                'Content & Reels Performance',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('Total published posts: ${_myPosts.length}'),
            ),
          ],
        ),
      ),
    );
  }

  void _openEditProfileDialog() {
    final nameCtrl = TextEditingController(text: _profile?['full_name'] ?? '');
    final bioCtrl = TextEditingController(text: _profile?['bio'] ?? '');
    final cityCtrl = TextEditingController(text: _profile?['city'] ?? '');
    final hometownCtrl =
        TextEditingController(text: _profile?['hometown'] ?? '');
    final workCtrl = TextEditingController(text: _profile?['work'] ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: bioCtrl,
                maxLength: 200,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Bio'),
              ),
              TextField(
                controller: cityCtrl,
                decoration: const InputDecoration(labelText: 'Current City'),
              ),
              TextField(
                controller: hometownCtrl,
                decoration: const InputDecoration(labelText: 'Hometown'),
              ),
              TextField(
                controller: workCtrl,
                decoration:
                    const InputDecoration(labelText: 'Work / Creator Role'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (_userId != null) {
                await _supabase.from('profiles').upsert({
                  'id': _userId!,
                  'email': _userEmail,
                  'full_name': nameCtrl.text.trim(),
                  'bio': bioCtrl.text.trim(),
                  'city': cityCtrl.text.trim(),
                  'hometown': hometownCtrl.text.trim(),
                  'work': workCtrl.text.trim(),
                });
              }
              if (mounted) Navigator.pop(ctx);
              _loadProfileData();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _openFollowListSheet({required bool showFollowers}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.65,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                showFollowers
                    ? 'Followers (${_followersList.length})'
                    : 'Following (${_followingList.length})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: (showFollowers ? _followersList : _followingList).isEmpty
                  ? Center(
                      child: Text(
                        showFollowers
                            ? 'No followers yet.'
                            : 'You are not following anyone yet.',
                      ),
                    )
                  : ListView.builder(
                      itemCount: (showFollowers
                              ? _followersList
                              : _followingList)
                          .length,
                      itemBuilder: (context, index) {
                        final item = (showFollowers
                            ? _followersList
                            : _followingList)[index];
                        final peerEmail = showFollowers
                            ? item['sender_email'].toString()
                            : item['receiver_email'].toString();
                        return ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFF1877F2),
                            child: Icon(Icons.person, color: Colors.white),
                          ),
                          title: Text(
                            peerEmail,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          trailing: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1877F2),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => DirectChatScreen(
                                    peerEmail: peerEmail,
                                    peerName: peerEmail,
                                  ),
                                ),
                              );
                            },
                            child: const Text('Message'),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSettingsScreen() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SettingsScreen()),
    );
    _loadProfileData();
  }

  @override
  Widget build(BuildContext context) {
    final displayName =
        (_profile?['full_name'] ?? _userEmail?.split('@').first ?? 'User')
            .toString();
    final bio = (_profile?['bio'] ?? '').toString();
    final avatarUrl = (_profile?['avatar_url'] ?? '').toString();
    final coverUrl = (_profile?['cover_url'] ?? '').toString();
    final city = (_profile?['city'] ?? '').toString();
    final hometown = (_profile?['hometown'] ?? '').toString();
    final work = (_profile?['work'] ?? '').toString();

    final filteredPosts = _myPosts.where((p) {
      if (_selectedSubTab == 'Photos') return p['image_url'] != null;
      if (_selectedSubTab == 'Reels') {
        return p['video_url'] != null || p['is_reel'] == true;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        foregroundColor: const Color(0xFF050505),
        title: Row(
          children: [
            Flexible(
              child: Text(
                displayName,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
            ),
            if (_isVerified) ...[
              const SizedBox(width: 5),
              const Icon(Icons.verified, color: Color(0xFF1877F2), size: 18),
            ],
          ],
        ),
        actions: [
          IconButton(
            icon:
                const Icon(Icons.insights_rounded, color: Color(0xFF1877F2)),
            onPressed: _openCreatorDashboardSheet,
          ),
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            onPressed: _openSettingsScreen,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadProfileData,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          height: 170,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: const Color(0xFFDFE3EE),
                            image: coverUrl.isNotEmpty
                                ? DecorationImage(
                                    image: NetworkImage(coverUrl),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                        ),
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: InkWell(
                            onTap: () => _uploadProfileImage(isCover: true),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Icon(Icons.camera_alt, size: 18),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 16,
                          bottom: -48,
                          child: Stack(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: CircleAvatar(
                                  radius: 50,
                                  backgroundColor: const Color(0xFF1877F2),
                                  backgroundImage: avatarUrl.isNotEmpty
                                      ? NetworkImage(avatarUrl)
                                      : null,
                                  child: avatarUrl.isEmpty
                                      ? Text(
                                          displayName[0].toUpperCase(),
                                          style: const TextStyle(
                                            fontSize: 34,
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                              Positioned(
                                right: 2,
                                bottom: 2,
                                child: InkWell(
                                  onTap: () =>
                                      _uploadProfileImage(isCover: false),
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE4E6EB),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                    child:
                                        const Icon(Icons.camera_alt, size: 16),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: 105,
                          bottom: -14,
                          child: InkWell(
                            onTap: _pickNoteSong,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black12,
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: Text(
                                _songNote,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 56),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  displayName,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (_isVerified) ...[
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.verified,
                                  color: Color(0xFF1877F2),
                                  size: 20,
                                ),
                              ],
                            ],
                          ),
                          if (_isProMode)
                            const Padding(
                              padding: EdgeInsets.only(top: 3),
                              child: Text(
                                'Digital creator • Professional Mode',
                                style: TextStyle(
                                  color: Color(0xFF1877F2),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          if (bio.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                bio,
                                style: const TextStyle(fontSize: 15),
                              ),
                            ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF1877F2),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const StudioScreen(),
                                    ),
                                  ),
                                  icon: const Icon(Icons.add_circle_outline),
                                  label: const Text('Add to story'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: _openEditProfileDialog,
                                  icon: const Icon(Icons.edit),
                                  label: const Text('Edit profile'),
                                ),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0xFFF0F2F5),
                                ),
                                onPressed: _openProfileMenuSheet,
                                icon: const Icon(Icons.more_horiz),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFE7F3FF),
                                foregroundColor: const Color(0xFF1877F2),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: _openCreatorDashboardSheet,
                              icon: const Icon(Icons.insights_rounded),
                              label: Text(
                                _isProMode
                                    ? 'Creator Dashboard • \$${_walletBalance.toStringAsFixed(2)}'
                                    : 'Professional Mode (${_followersList.length}/20 Followers)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              InkWell(
                                onTap: () =>
                                    _openFollowListSheet(showFollowers: true),
                                child: Text(
                                  '${_followersList.length} Followers',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              const Text('  •  '),
                              InkWell(
                                onTap: () =>
                                    _openFollowListSheet(showFollowers: false),
                                child: Text(
                                  '${_followingList.length} Following',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 24),
                          if (work.isNotEmpty)
                            _buildGlanceRow(Icons.work, work),
                          if (city.isNotEmpty)
                            _buildGlanceRow(Icons.location_on, 'Lives in $city'),
                          if (hometown.isNotEmpty)
                            _buildGlanceRow(Icons.home, 'From $hometown'),
                          const SizedBox(height: 8),
                          Row(
                            children: ['All', 'Photos', 'Reels'].map((tab) {
                              final selected = _selectedSubTab == tab;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(tab),
                                  selected: selected,
                                  selectedColor: const Color(0xFFE7F3FF),
                                  onSelected: (_) =>
                                      setState(() => _selectedSubTab = tab),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (filteredPosts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(child: Text('No posts yet')),
                      )
                    else
                      ...filteredPosts.map((p) {
                        final int views = (p['views_count'] ??
                            p['views'] ??
                            ((p['likes_count'] ?? 0) * 4)) as int;
                        final int likes = (p['likes_count'] ?? 0) as int;
                        final int durSec = (p['duration_seconds'] ?? 30) as int;
                        final int watchMins = ((views * durSec) / 60).round();
                        final int reach = (views * 0.78).round();

                        return Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          elevation: 0.5,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              ListTile(
                                leading: p['image_url'] != null
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          p['image_url'],
                                          width: 52,
                                          height: 52,
                                          fit: BoxFit.cover,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.videocam,
                                        color: Color(0xFF1877F2),
                                        size: 36,
                                      ),
                                title: Text(
                                  (p['content'] ?? 'NB Tok Post').toString(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text('$views Views • $likes Likes'),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 0, 12, 10),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFF1877F2),
                                      backgroundColor: const Color(0xFFE7F3FF),
                                      side: BorderSide.none,
                                      shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),

                                    onPressed: () {
                                      showModalBottomSheet(
                                        context: context,
                                        backgroundColor: Colors.white,
                                        shape: const RoundedRectangleBorder(
                                          borderRadius: BorderRadius.vertical(
                                            top: Radius.circular(20),
                                          ),
                                        ),
                                        builder: (_) => Padding(
                                          padding: const EdgeInsets.all(20),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Post Insights (Facebook Style)',
                                                style: TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              const SizedBox(height: 14),
                                              _buildGlanceRow(
                                                Icons.visibility_rounded,
                                                'Total Views: $views',
                                              ),
                                              _buildGlanceRow(
                                                Icons.groups_rounded,
                                                'Accounts Reached: $reach',
                                              ),
                                              _buildGlanceRow(
                                                Icons.thumb_up_alt_rounded,
                                                'Reactions & Likes: $likes',
                                              ),
                                              _buildGlanceRow(
                                                Icons.timer_rounded,
                                                'Watch Time: $watchMins mins',
                                              ),
                                              const SizedBox(height: 10),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.insights_rounded,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'See Insights',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildGlanceRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF65676B)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }
}
