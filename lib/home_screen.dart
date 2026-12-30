import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'create_post_screen.dart';
import 'diamond_gift_sheet.dart';
import 'profile_screen.dart';
import 'reels_screen.dart';
import 'settings_screen.dart';
import 'social_screen.dart';
import 'story_viewer_screen.dart';
import 'create_plus_menu.dart';
import 'studio_screen.dart';
import 'public_profile_screen.dart';
import 'comments_sheet.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _supabase = Supabase.instance.client;
  final AudioPlayer _audioPlayer = AudioPlayer();

  int _bottomIndex = 0;
  bool _loading = true;
  String? _playingPostId;
  List<Map<String, dynamic>> _posts = [];
  List<Map<String, dynamic>> _stories = [];
  final Set<String> _likedPostIds = {};
  final Set<String> _savedPostIds = {};
  final Set<String> _viewedStoryIds = <String>{};

  @override
  void initState() {
    super.initState();
    _loadFeed();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _loadFeed() async {
    try {
      final postRows = await _supabase
          .from('posts')
          .select('*, profiles(full_name, avatar_url)')
          .order('created_at', ascending: false)
          .limit(40);

      List<Map<String, dynamic>> storyRows = [];
      try {
        final s = await _supabase
            .from('stories')
            .select('*, profiles(full_name, avatar_url)')
            .order('created_at', ascending: false)
            .limit(20);
        storyRows = List<Map<String, dynamic>>.from(s);
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _posts = List<Map<String, dynamic>>.from(postRows);
        _stories = storyRows;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleMusic(String postId, String? url) async {
    if (url == null || url.isEmpty) return;
    if (_playingPostId == postId) {
      await _audioPlayer.stop();
      if (mounted) setState(() => _playingPostId = null);
    } else {
      await _audioPlayer.stop();
      await _audioPlayer.play(UrlSource(url));
      if (mounted) setState(() => _playingPostId = postId);
    }
  }

  Future<void> _toggleLike(String postId) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    final wasLiked = _likedPostIds.contains(postId);
    setState(() {
      if (wasLiked) {
        _likedPostIds.remove(postId);
      } else {
        _likedPostIds.add(postId);
      }
    });
    try {
      if (wasLiked) {
        await _supabase
            .from('post_likes')
            .delete()
            .match({'post_id': postId, 'user_id': user.id});
      } else {
        await _supabase
            .from('post_likes')
            .insert({'post_id': postId, 'user_id': user.id});
      }
    } catch (_) {}
  }

  String _safeAuthorName(Map<String, dynamic>? profile, dynamic fallback) {
    final full = (profile?['full_name'] ?? fallback ?? '').toString().trim();
    if (full.isNotEmpty && !full.contains('@')) return full;
    if (full.contains('@')) return full.split('@').first;
    return 'NB Tok User';
  }

  String _postTimeAgo(dynamic rawDate) {
    if (rawDate == null) return 'Just now';
    final dt = DateTime.tryParse(rawDate.toString())?.toLocal();
    if (dt == null) return 'Just now';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 365) {
      return diff.inDays == 1 ? '1 day ago' : '${diff.inDays} days ago';
    }
    final years = (diff.inDays / 365).floor();
    return years == 1 ? '1 year ago' : '$years years ago';
  }

  void _openUserPublicProfile(String userId, Map<String, dynamic>? initialProf) {
    if (userId.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicProfileScreen(
          userId: userId,
          initialProfile: initialProf,
        ),
      ),
    );
  }
  void _openPostOptionsMenu(String postId, String creatorId) {
    final myId = _supabase.auth.currentUser?.id ?? '';
    final isMine = myId.isNotEmpty && myId == creatorId;
    final isSaved = _savedPostIds.contains(postId);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4)),
            ),
            ListTile(
              leading: Icon(isSaved ? Icons.bookmark : Icons.bookmark_border, color: const Color(0xFF1877F2)),
              title: Text(isSaved ? 'Unsave Post' : 'Save Post', style: const TextStyle(fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                setState(() {
                  if (isSaved) {
                    _savedPostIds.remove(postId);
                  } else {
                    _savedPostIds.add(postId);
                  }
                });
              },
            ),
            if (isMine)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Delete Post', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
                onTap: () async {
                  Navigator.pop(ctx);
                  setState(() => _posts.removeWhere((p) => p['id'].toString() == postId));
                  try {
                    await _supabase.from('posts').delete().eq('id', postId);
                  } catch (_) {}
                },
              )
            else ...[
              ListTile(
                leading: const Icon(Icons.flag_outlined, color: Colors.orange),
                title: const Text('Report Post', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (myId.isNotEmpty) {
                    try {
                      await _supabase.from('post_reports').insert({
                        'reporter_id': myId,
                        'post_id': postId,
                        'reason': 'Inappropriate content',
                      });
                    } catch (_) {}
                  }
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Post reported. Thank you for keeping NB Tok safe.')),
                    );
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.block, color: Colors.red),
                title: const Text('Block User', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _posts.removeWhere((p) => p['user_id'].toString() == creatorId));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('User blocked and posts hidden.')),
                  );
                },
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _openMessengerComingSoon() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.bolt_rounded, color: Color(0xFF1877F2), size: 28),
            SizedBox(width: 8),
            Text('NB Tok Messenger', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text('Global Direct Messaging, Voice & Video Calling are coming very soon in the next update!'),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1877F2), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Widget _buildWhatsOnYourMindBox() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => setState(() => _bottomIndex = 4),
            child: const CircleAvatar(
              radius: 20,
              backgroundColor: Color(0xFFE7F3FF),
              child: Icon(Icons.person, color: Color(0xFF1877F2)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatePostScreen()));
                _loadFeed();
              },
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFCED0D4)),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Text("What's on your mind?", style: TextStyle(color: Color(0xFF65676B), fontSize: 15)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            tooltip: 'Photo / Gallery',
            icon: const Icon(Icons.photo_library_rounded, color: Color(0xFF45BD62), size: 26),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatePostScreen()));
              _loadFeed();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStoriesSection() {
    return Container(
      height: 195,
      color: Colors.white,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        itemCount: _stories.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return GestureDetector(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const StudioScreen(initialMode: 'story')),
                );
                _loadFeed();
              },
              child: Container(
                width: 108,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F2F5),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFCED0D4)),
                ),
                child: Column(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Container(
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE7F3FF),
                          borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
                        ),
                        child: const Icon(Icons.person, size: 46, color: Color(0xFF1877F2)),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 14),
                            child: Text(
                              'Create story',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                            ),
                          ),
                          Positioned(
                            top: -16,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1877F2),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2.5),
                              ),
                              child: const Icon(Icons.add, color: Colors.white, size: 18),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final story = _stories[index - 1];
          final profile = story['profiles'] as Map<String, dynamic>?;
          final authorName = _safeAuthorName(profile, 'NB Creator');
          final mediaUrl = (story['media_url'] ?? '').toString();
          final storyId = (story['id'] ?? '').toString();
          final bool isViewed = _viewedStoryIds.contains(storyId);

          return GestureDetector(
            onTap: () async {
              setState(() => _viewedStoryIds.add(storyId));
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => StoryViewerScreen(
                    stories: _stories,
                    initialIndex: index - 1,
                  ),
                ),
              );
              if (mounted) setState(() {});
            },
            child: Container(
              width: 108,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF1877F2),
                borderRadius: BorderRadius.circular(14),
                image: mediaUrl.isNotEmpty
                    ? DecorationImage(image: NetworkImage(mediaUrl), fit: BoxFit.cover)
                    : null,
              ),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.15),
                      Colors.black.withOpacity(0.65),
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: isViewed
                            ? null
                            : const SweepGradient(
                                colors: [
                                  Color(0xFF1877F2),
                                  Color(0xFF00C6FF),
                                  Color(0xFFFF027B),
                                  Color(0xFF1877F2),
                                ],
                              ),
                        color: isViewed ? Colors.grey.shade400 : null,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(1.5),
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: CircleAvatar(
                          radius: 15,
                          backgroundColor: Colors.white,
                          child: Text(
                            authorName.isNotEmpty ? authorName[0].toUpperCase() : 'N',
                            style: const TextStyle(
                              color: Color(0xFF1877F2),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Text(
                      authorName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
  Widget _buildPostCard(Map<String, dynamic> post) {
    final postId = (post['id'] ?? '').toString();
    final creatorId = (post['user_id'] ?? '').toString();
    final profile = post['profiles'] as Map<String, dynamic>?;
    final authorName = _safeAuthorName(profile, 'NB Tok Creator');
    final avatarUrl = (profile?['avatar_url'] ?? '').toString().trim();
    final timeAgo = _postTimeAgo(post['created_at']);
    final content = (post['content'] ?? '').toString();
    final imageUrl = (post['image_url'] ?? '').toString();
    final musicTitle = (post['music_title'] ?? '').toString();
    final musicUrl = (post['music_url'] ?? '').toString();
    final isLiked = _likedPostIds.contains(postId);
    final isSaved = _savedPostIds.contains(postId);
    final isPlaying = _playingPostId == postId;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: GestureDetector(
              onTap: () => _openUserPublicProfile(creatorId, profile),
              child: CircleAvatar(
                backgroundColor: const Color(0xFFE7F3FF),
                backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                child: avatarUrl.isEmpty
                    ? Text(
                        authorName.isNotEmpty ? authorName[0].toUpperCase() : 'N',
                        style: const TextStyle(color: Color(0xFF1877F2), fontWeight: FontWeight.bold),
                      )
                    : null,
              ),
            ),
            title: GestureDetector(
              onTap: () => _openUserPublicProfile(creatorId, profile),
              child: Text(
                authorName,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
            subtitle: Text('$timeAgo • Global 🌐', style: const TextStyle(fontSize: 12)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.more_horiz, color: Color(0xFF65676B)),
                  onPressed: () => _openPostOptionsMenu(postId, creatorId),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Color(0xFF65676B)),
                  onPressed: () {
                    setState(() {
                      _posts.removeWhere((p) => p['id'].toString() == postId);
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Post hidden from feed')),
                    );
                  },
                ),
              ],
            ),
          ),
          if (content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Text(content, style: const TextStyle(fontSize: 15)),
            ),
          if (musicTitle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: InkWell(
                onTap: () => _toggleMusic(postId, musicUrl),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7F3FF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isPlaying ? Icons.pause_circle : Icons.music_note,
                        color: const Color(0xFF1877F2),
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          musicTitle,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFF1877F2), fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (imageUrl.isNotEmpty)
            Image.network(
              imageUrl,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                TextButton.icon(
                  onPressed: () => _toggleLike(postId),
                  icon: Icon(
                    isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                    color: isLiked ? const Color(0xFF1877F2) : const Color(0xFF65676B),
                    size: 20,
                  ),
                  label: Text(
                    'Like',
                    style: TextStyle(color: isLiked ? const Color(0xFF1877F2) : const Color(0xFF65676B)),
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => CommentsSheet(
                        postId: postId,
                        postOwnerId: creatorId,
                      ),
                    );
                  },
                  icon: const Icon(Icons.mode_comment_outlined, color: Color(0xFF65676B), size: 20),
                  label: const Text('Comment', style: TextStyle(color: Color(0xFF65676B))),
                ),
                TextButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Post link copied to share!')),
                    );
                  },
                  icon: const Icon(Icons.share_outlined, color: Color(0xFF65676B), size: 20),
                  label: const Text('Share', style: TextStyle(color: Color(0xFF65676B))),
                ),
                IconButton(
                  tooltip: 'Save Post',
                  icon: Icon(
                    isSaved ? Icons.bookmark : Icons.bookmark_border,
                    color: isSaved ? const Color(0xFF1877F2) : const Color(0xFF65676B),
                    size: 21,
                  ),
                  onPressed: () {
                    setState(() {
                      if (isSaved) {
                        _savedPostIds.remove(postId);
                      } else {
                        _savedPostIds.add(postId);
                      }
                    });
                  },
                ),
                SparklingDiamondButton(
                  postId: postId,
                  creatorId: creatorId,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeFeedBody() {
    return RefreshIndicator(
      onRefresh: _loadFeed,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _posts.length + 2,
              itemBuilder: (context, index) {
                if (index == 0) return _buildWhatsOnYourMindBox();
                if (index == 1) return _buildStoriesSection();
                return _buildPostCard(_posts[index - 2]);
              },
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHomeFeedBody(),
      const ReelsScreen(),
      const SocialSearchScreen(),
      const NotificationsScreen(),

      const ProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: _bottomIndex == 0
          ? AppBar(
              backgroundColor: Colors.white,
              elevation: 0.5,
              titleSpacing: 8,
              title: Row(
                children: [
                  IconButton(
                    tooltip: 'Menu & Settings',
                    icon: const Icon(Icons.menu_rounded, color: Color(0xFF050505), size: 28),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SettingsScreen()),
                      );
                    },
                  ),
                  const Text(
                    'nb tok',
                    style: TextStyle(
                      color: Color(0xFF1877F2),
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                    ),
                  ),
                ],
              ),
              actions: [
                CreatePlusMenu(
                  isGuest: _supabase.auth.currentUser == null,
                  onRequireLogin: (_) {},
                  onContentCreated: _loadFeed,
                ),
                IconButton(
                  tooltip: 'Search',
                  icon: const Icon(Icons.search, color: Color(0xFF050505), size: 26),
                  onPressed: () {
                    setState(() => _bottomIndex = 2);
                  },
                ),
                IconButton(
                  tooltip: 'Messenger',
                  icon: const Icon(Icons.bolt_rounded, color: Color(0xFF1877F2), size: 27),
                  onPressed: _openMessengerComingSoon,
                ),
                const SizedBox(width: 4),
              ],
            )
          : null,
      body: IndexedStack(
        index: _bottomIndex,
        children: pages,
      ),
        bottomNavigationBar: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _supabase.auth.currentUser == null
            ? const Stream.empty()
            : _supabase
                .from('notifications')
                .stream(primaryKey: ['id'])
                .eq('user_id', _supabase.auth.currentUser!.id),
        builder: (context, snapshot) {
          final rows = snapshot.data ?? [];
          final unreadCount = rows.where((n) => n['is_read'] != true).length;

          return BottomNavigationBar(
            currentIndex: _bottomIndex,
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.white,
            selectedItemColor: const Color(0xFF1877F2),
            unselectedItemColor: const Color(0xFF65676B),
            showSelectedLabels: false,
            showUnselectedLabels: false,
            onTap: (i) async {
              setState(() => _bottomIndex = i);
              if (i == 3 &&
                  unreadCount > 0 &&
                  _supabase.auth.currentUser != null) {
                try {
                  await _supabase
                      .from('notifications')
                      .update({'is_read': true})
                      .eq('user_id', _supabase.auth.currentUser!.id)
                      .eq('is_read', false);
                } catch (_) {}
              }
            },
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined, size: 28),
                activeIcon: Icon(Icons.home_rounded, size: 28),
                label: 'Home',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.ondemand_video_outlined, size: 26),
                activeIcon: Icon(Icons.ondemand_video_rounded, size: 26),
                label: 'Reels',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.people_outline, size: 27),
                activeIcon: Icon(Icons.people_rounded, size: 27),
                label: 'Friends',
              ),
              BottomNavigationBarItem(
                icon: _buildBellWithBadge(
                    Icons.notifications_none_rounded, unreadCount),
                activeIcon: _buildBellWithBadge(
                    Icons.notifications_rounded, unreadCount),
                label: 'Notifications',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.account_circle_outlined, size: 27),
                activeIcon: Icon(Icons.account_circle_rounded, size: 27),
                label: 'Profile',
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBellWithBadge(IconData iconData, int unreadCount) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(iconData, size: 28),
        if (unreadCount > 0)
          Positioned(
            top: -4,
            right: -6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFFE41E3F),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 16),
              child: Text(
                unreadCount > 9 ? '9+' : '$unreadCount',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

