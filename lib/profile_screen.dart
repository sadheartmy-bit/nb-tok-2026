import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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
    final rate = followers >= 100 ? 0.02 : 0.01;
    return followers * rate;
  }

  Future<void> _loadProfileData() async {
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
      bool proNotified =
          (profRes?['pro_unlock_notified'] ?? false) == true;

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

      if (mounted) {
        setState(() {
          _profile = profRes;
          _myPosts = List<Map<String, dynamic>>.from(postsRes);
          _followersList = fList;
          _followingList = List<Map<String, dynamic>>.from(followingRes);
          _isProMode = proEnabled;
          _walletBalance = effectiveBalance;
          _isLoading = false;
        });

        if (followerCount >= 20 && !proNotified) {
          await _supabase.from('profiles').upsert({
            'id': _userId!,
            'email': _userEmail,
            'pro_unlock_notified': true,
          });
          if (mounted) _showProUnlockedDialog();
        }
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
          'Congratulations! You have reached 20 followers on NB Tok Global. Your Professional Mode is now ON automatically, and you are now eligible to earn money from followers balance.',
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
          content: Text(
            'Professional Mode unlocks automatically when you reach 20 followers. You will earn balance as your followers grow.\n\nCurrent followers: $count / 20',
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
                  MaterialPageRoute(
                                   builder: (_) => const SettingsScreen(),

                 

                  ),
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
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final displayName =
        (_profile?['full_name'] ?? _userEmail ?? 'NB Tok Creator').toString();
    final bio = (_profile?['bio'] ?? '').toString();
    final city = (_profile?['city'] ?? '').toString();
    final hometown = (_profile?['hometown'] ?? '').toString();
    final work = (_profile?['work'] ?? '').toString();
    final coverUrl = _profile?['cover_url'];
    final avatarUrl = _profile?['avatar_url'];

    final filteredPosts = _myPosts.where((p) {
      if (_selectedSubTab == 'Reels') {
        return p['post_type'] == 'reel' || p['video_url'] != null;
      }
      if (_selectedSubTab == 'Photos') {
        return p['image_url'] != null;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: RefreshIndicator(
        onRefresh: _loadProfileData,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Container(
                  height: 225,
                  width: double.infinity,
                  color: Colors.grey.shade300,
                  child: coverUrl != null && coverUrl.toString().isNotEmpty
                      ? Image.network(coverUrl, fit: BoxFit.cover)
                      : Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF2C5364), Color(0xFF0F2027)],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                ),
                Positioned(
                  top: MediaQuery.of(context).padding.top + 8,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.menu,
                            color: Colors.white, size: 28),
                        onPressed: _openProfileMenuSheet,
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'For you',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.black54,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.search,
                              color: Colors.white, size: 20),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                                                builder: (_) => SocialScreen(),

                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.black54,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.more_horiz,
                              color: Colors.white, size: 20),
                          onPressed: _openProfileMenuSheet,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.white,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.camera_alt,
                          color: Colors.black87, size: 19),
                      onPressed: () => _uploadProfileImage(isCover: true),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -62,
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _pickNoteSong,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          margin: const EdgeInsets.only(bottom: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 6,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            _songNote,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.black87,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 62,
                            backgroundColor: Colors.white,
                            child: CircleAvatar(
                              radius: 58,
                              backgroundColor: const Color(0xFF1877F2),
                              backgroundImage: avatarUrl != null &&
                                      avatarUrl.toString().isNotEmpty
                                  ? NetworkImage(avatarUrl)
                                  : null,
                              child: avatarUrl == null ||
                                      avatarUrl.toString().isEmpty
                                  ? const Icon(Icons.person,
                                      size: 56, color: Colors.white)
                                  : null,
                            ),
                          ),
                          Positioned(
                            bottom: 2,
                            right: 2,
                            child: CircleAvatar(
                              radius: 18,
                              backgroundColor: const Color(0xFFE4E6EB),
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.camera_alt,
                                    size: 18, color: Colors.black87),
                                onPressed: () =>
                                    _uploadProfileImage(isCover: false),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 70),
            Center(
              child: Column(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF050505),
                        ),
                      ),
                      if (_isProMode) ...[
                        const SizedBox(width: 5),
                        const Icon(
                          Icons.verified,
                          color: Color(0xFF1877F2),
                          size: 20,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _isProMode ? 'Digital creator' : 'Personal profile',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF65676B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      InkWell(
                        onTap: () =>
                            _openFollowListSheet(showFollowers: true),
                        child: Text(
                          '${_followersList.length} followers',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color: Color(0xFF050505),
                          ),
                        ),
                      ),
                      const Text('  •  ',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      InkWell(
                        onTap: () =>
                            _openFollowListSheet(showFollowers: false),
                        child: Text(
                          '${_followingList.length} following',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color: Color(0xFF050505),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (bio.isNotEmpty)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                child: Text(
                  bio,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14.5,
                    color: Color(0xFF050505),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1877F2),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: _openCreatorDashboardSheet,
                      icon: Icon(
                        _isProMode ? Icons.bar_chart_rounded : Icons.lock_outline,
                        size: 20,
                      ),
                      label: const Text(
                        'Dashboard',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 5,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE4E6EB),
                        foregroundColor: const Color(0xFF050505),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const StudioScreen(initialMode: 'reel'),
                          ),
                        );
                        _loadProfileData();
                      },
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text(
                        'Create',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: _openEditProfileDialog,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE4E6EB),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.edit,
                          size: 20, color: Color(0xFF050505)),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 16, thickness: 1, color: Color(0xFFE4E6EB)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: ['All', 'Reels', 'Photos'].map((tab) {
                  final isSel = _selectedSubTab == tab;
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedSubTab = tab),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSel
                              ? const Color(0xFFE7F3FF)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          tab,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color: isSel
                                ? const Color(0xFF1877F2)
                                : const Color(0xFF65676B),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const Divider(height: 16, thickness: 6, color: Color(0xFFF0F2F5)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'At a glance',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF050505),
                        ),
                      ),
                      TextButton(
                        onPressed: _openEditProfileDialog,
                        child: const Text(
                          'See all',
                          style: TextStyle(
                            color: Color(0xFF1877F2),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (city.isNotEmpty)
                    _buildGlanceRow(Icons.location_on_outlined, 'Lives in $city'),
                  if (hometown.isNotEmpty)
                    _buildGlanceRow(Icons.home_outlined, 'From $hometown'),
                  if (work.isNotEmpty)
                    _buildGlanceRow(Icons.work_outline, 'Works at $work'),
                  if (city.isEmpty && hometown.isEmpty && work.isEmpty)
                    _buildGlanceRow(
                        Icons.info_outline, 'Tap "See all" to add your details'),
                ],
              ),
            ),
            const Divider(height: 16, thickness: 6, color: Color(0xFFF0F2F5)),
            if (filteredPosts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(
                  child: Text(
                    'No posts in this section yet.',
                    style: TextStyle(color: Color(0xFF65676B)),
                  ),
                ),
              )
            else
              ...filteredPosts.map(
                (p) => Card(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  elevation: 0.5,
                  child: ListTile(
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
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('Likes: ${p['likes_count'] ?? 0}'),
                  ),
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildGlanceRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF65676B), size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 15,
                color: Color(0xFF050505),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
