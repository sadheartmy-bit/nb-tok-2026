import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_screen.dart';
import 'studio_screen.dart';
import 'social_screen.dart';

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
  List<String> _blockedEmails = [];
  List<Map<String, dynamic>> _followersList = [];
  List<Map<String, dynamic>> _followingList = [];
  String _selectedSubTab = 'All';
  bool _isLoading = true;

  String? get _userId => _supabase.auth.currentUser?.id;
  String? get _userEmail => _supabase.auth.currentUser?.email;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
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

      final blockedRes = await _supabase
          .from('blocked_users')
          .select('blocked_email')
          .eq('blocker_id', _userId!);

      final followersRes = await _supabase
          .from('friendships')
          .select()
          .eq('receiver_email', _userEmail ?? '');

      final followingRes = await _supabase
          .from('friendships')
          .select()
          .eq('sender_email', _userEmail ?? '');

      if (mounted) {
        setState(() {
          _profile = profRes;
          _myPosts = List<Map<String, dynamic>>.from(postsRes);
          _blockedEmails = (blockedRes as List)
              .map((e) => e['blocked_email'].toString())
              .toList();
          _followersList = List<Map<String, dynamic>>.from(followersRes);
          _followingList = List<Map<String, dynamic>>.from(followingRes);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openFollowListSheet({required bool showFollowers}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final list = showFollowers ? _followersList : _followingList;
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.65,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    showFollowers
                        ? 'Followers (${_followersList.length})'
                        : 'Following (${_followingList.length})',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: list.isEmpty
                      ? Center(
                          child: Text(showFollowers
                              ? 'No followers yet.'
                              : 'You are not following anyone yet.'),
                        )
                      : ListView.builder(
                          itemCount: list.length,
                          itemBuilder: (context, index) {
                            final item = list[index];
                            final peerEmail = showFollowers
                                ? item['sender_email'].toString()
                                : item['receiver_email'].toString();
                            return ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFF1877F2),
                                child: Icon(Icons.person, color: Colors.white),
                              ),
                              title: Text(peerEmail,
                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Row(
                                children: [
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1877F2),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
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
                                    icon: const Icon(Icons.chat, size: 16),
                                    label: const Text('Message'),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    onPressed: () async {
                                      await _supabase
                                          .from('friendships')
                                          .delete()
                                          .eq('id', item['id'].toString());
                                      setState(() {
                                        if (showFollowers) {
                                          _followersList.removeAt(index);
                                        } else {
                                          _followingList.removeAt(index);
                                        }
                                      });
                                      setModalState(() {});
                                    },
                                    child: Text(showFollowers ? 'Remove' : 'Unfollow'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
  Future<void> _uploadProfileImage({required bool isCover}) async {
    if (_userId == null) return;
    final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null) return;

    final file = File(picked.path);
    final ext = picked.path.split('.').last;
    final fileName = '${isCover ? 'cover' : 'avatar'}_${_userId}_${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _supabase.storage.from('post_images').upload(fileName, file);
    final url = _supabase.storage.from('post_images').getPublicUrl(fileName);

    await _supabase.from('profiles').upsert({
      'id': _userId!,
      'email': _userEmail,
      isCover ? 'cover_url' : 'avatar_url': url,
    });
    _loadProfileData();
  }

  void _openEditProfileDialog() {
    final nameCtrl = TextEditingController(text: _profile?['full_name'] ?? '');
    final bioCtrl = TextEditingController(text: _profile?['bio'] ?? '');
    final cityCtrl = TextEditingController(text: _profile?['city'] ?? '');
    final workCtrl = TextEditingController(text: _profile?['work'] ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
              const SizedBox(height: 8),
              TextField(
                controller: bioCtrl,
                maxLength: 300,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Bio (up to 300 characters)'),
              ),
              TextField(controller: cityCtrl, decoration: const InputDecoration(labelText: 'Lives in (City)')),
              TextField(controller: workCtrl, decoration: const InputDecoration(labelText: 'Work / Creator')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (_userId != null) {
                await _supabase.from('profiles').upsert({
                  'id': _userId!,
                  'email': _userEmail,
                  'full_name': nameCtrl.text.trim(),
                  'bio': bioCtrl.text.trim(),
                  'city': cityCtrl.text.trim(),
                  'work': workCtrl.text.trim(),
                });
                if (mounted) Navigator.pop(ctx);
                _loadProfileData();
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _openSettingsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Settings & Privacy',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Divider(),
                const Text('Blocked Users',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                if (_blockedEmails.isEmpty)
                  const Text('No blocked users.', style: TextStyle(color: Colors.grey))
                else
                  ..._blockedEmails.map((email) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.block, color: Colors.red),
                        title: Text(email),
                        trailing: OutlinedButton(
                          onPressed: () async {
                            await _supabase
                                .from('blocked_users')
                                .delete()
                                .eq('blocker_id', _userId!)
                                .eq('blocked_email', email);
                            setState(() => _blockedEmails.remove(email));
                            setModalState(() {});
                          },
                          child: const Text('Unblock'),
                        ),
                      )),
                const Divider(height: 24),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text('Log Out', style: TextStyle(color: Colors.red)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _supabase.auth.signOut();
                    if (mounted) {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const AuthScreen()),
                        (route) => false,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    final displayName = (_profile?['full_name'] ?? _userEmail ?? 'NB Tok User').toString();
    final bio = (_profile?['bio'] ?? '').toString();
    final city = (_profile?['city'] ?? '').toString();
    final work = (_profile?['work'] ?? '').toString();
    final coverUrl = _profile?['cover_url'];
    final avatarUrl = _profile?['avatar_url'];

    final filteredPosts = _myPosts.where((p) {
      if (_selectedSubTab == 'Reels') return p['post_type'] == 'reel' || p['video_url'] != null;
      if (_selectedSubTab == 'Photos') return p['image_url'] != null;
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadProfileData,
      child: ListView(
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                height: 175,
                width: double.infinity,
                color: Colors.grey.shade300,
                child: coverUrl != null && coverUrl.toString().isNotEmpty
                    ? Image.network(coverUrl, fit: BoxFit.cover)
                    : const Center(child: Icon(Icons.landscape, size: 50, color: Colors.grey)),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: CircleAvatar(
                  backgroundColor: Colors.black54,
                  child: IconButton(
                    icon: const Icon(Icons.settings, color: Colors.white),
                    onPressed: _openSettingsSheet,
                  ),
                ),
              ),
              Positioned(
                bottom: 10,
                right: 10,
                child: CircleAvatar(
                  backgroundColor: Colors.white,
                  child: IconButton(
                    icon: const Icon(Icons.camera_alt, color: Colors.black87),
                    onPressed: () => _uploadProfileImage(isCover: true),
                  ),
                ),
              ),
              Positioned(
                bottom: -50,
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 54,
                      backgroundColor: Colors.white,
                      child: CircleAvatar(
                        radius: 50,
                        backgroundColor: const Color(0xFF1877F2),
                        backgroundImage: avatarUrl != null && avatarUrl.toString().isNotEmpty
                            ? NetworkImage(avatarUrl)
                            : null,
                        child: avatarUrl == null || avatarUrl.toString().isEmpty
                            ? const Icon(Icons.person, size: 52, color: Colors.white)
                            : null,
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: CircleAvatar(
                        radius: 17,
                        backgroundColor: Colors.grey.shade200,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.camera_alt, size: 18, color: Colors.black87),
                          onPressed: () => _uploadProfileImage(isCover: false),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 58),
          Center(
            child: Column(
              children: [
                Text(displayName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    InkWell(
                      onTap: () => _openFollowListSheet(showFollowers: true),
                      child: Text(
                        '${_followersList.length} followers',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1877F2)),
                      ),
                    ),
                    const Text('  •  '),
                    InkWell(
                      onTap: () => _openFollowListSheet(showFollowers: false),
                      child: Text(
                        '${_followingList.length} following',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1877F2)),
                      ),
                    ),
                  ],
                ),
                if (bio.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: Text(
                      bio,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, color: Colors.black87),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1877F2),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const StudioScreen(initialMode: 'reel')),
                      );
                      _loadProfileData();
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Create'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openEditProfileDialog,
                    icon: const Icon(Icons.edit, size: 18),
                    label: const Text('Edit Profile'),
                  ),
                ),
              ],
            ),
          ),
          if (city.isNotEmpty || work.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (city.isNotEmpty) ListTile(dense: true, leading: const Icon(Icons.location_on), title: Text('Lives in $city')),
                  if (work.isNotEmpty) ListTile(dense: true, leading: const Icon(Icons.work), title: Text(work)),
                ],
              ),
            ),
          const Divider(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: ['All', 'Reels', 'Photos'].map((tab) {
              final isSel = _selectedSubTab == tab;
              return TextButton(
                onPressed: () => setState(() => _selectedSubTab = tab),
                child: Text(
                  tab,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isSel ? const Color(0xFF1877F2) : Colors.grey,
                  ),
                ),
              );
            }).toList(),
          ),
          const Divider(),
          if (filteredPosts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No posts in this section yet.')),
            )
          else
            ...filteredPosts.map((p) => Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    leading: p['image_url'] != null
                        ? Image.network(p['image_url'], width: 50, height: 50, fit: BoxFit.cover)
                        : const Icon(Icons.videocam, color: Color(0xFF1877F2), size: 36),
                    title: Text((p['content'] ?? 'NB Tok Post').toString(), maxLines: 2),
                    subtitle: Text('Likes: ${p['likes_count'] ?? 0}'),
                  ),
                )),
        ],
      ),
    );
  }
}
