import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'auth_screen.dart';
import 'create_post_screen.dart';
import 'comment_screen.dart';
import 'studio_screen.dart';
import 'story_viewer_screen.dart';
import 'social_screen.dart';
import 'profile_screen.dart';
import 'diamond_gift_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _supabase = Supabase.instance.client;
  int _currentTab = 0;
  bool _isLoading = true;
  List<Map<String, dynamic>> _posts = [];
  List<Map<String, dynamic>> _stories = [];
  List<Map<String, dynamic>> _suggestedUsers = [];
  final Set<String> _likedPostIds = {};
  final Set<String> _savedPostIds = {};
  final Set<String> _hiddenPostIds = {};
  final Set<String> _blockedEmails = {};
  final Set<String> _sentFriendRequests = {};
  final Set<String> _viewedStoryIds = {};
  Map<String, dynamic>? _activeDraft;

  bool get _isGuest => _supabase.auth.currentSession == null;
  String? get _currentUserId => _supabase.auth.currentUser?.id;
  String? get _currentUserEmail => _supabase.auth.currentUser?.email;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade700 : const Color(0xFF1877F2),
      ),
    );
  }

  void _showAccountRequiredDialog(String action) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Login Required'),
        content: Text('Please log in or create an account to $action.'),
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
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AuthScreen()),
              );
            },
            child: const Text('Log In'),
          ),
        ],
      ),
    );
  }

  void _showGoLiveComingSoonDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 26,
              backgroundColor: Color(0xFFFFEBEE),
              child: Icon(Icons.sensors, color: Colors.red, size: 28),
            ),
            const SizedBox(height: 12),
            const Text(
              'NB Tok Live – Coming Soon',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Live video streaming is being upgraded for global HD broadcast and will unlock in our next official update.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1877F2),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Got It'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadDraftBanner() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('nb_tok_active_draft');
      if (mounted) {
        setState(() => _activeDraft = raw != null ? jsonDecode(raw) : null);
      }
    } catch (_) {}
  }

  Future<void> _loadAllData() async {
    if (mounted) setState(() => _isLoading = true);
    await _loadDraftBanner();
    try {
      final postsRes = await _supabase
          .from('posts')
          .select()
          .order('created_at', ascending: false);
      final cutoff24h =
          DateTime.now().subtract(const Duration(hours: 24)).toIso8601String();
      final storiesRes = await _supabase
          .from('stories')
          .select()
          .gte('created_at', cutoff24h)
          .order('created_at', ascending: false);
      final profilesRes = await _supabase.from('profiles').select().limit(15);

      if (!_isGuest && _currentUserId != null) {
        final savedRes = await _supabase
            .from('saved_posts')
            .select('post_id')
            .eq('user_id', _currentUserId!);
        _savedPostIds
          ..clear()
          ..addAll((savedRes as List).map((e) => e['post_id'].toString()));

        final viewedRes = await _supabase
            .from('story_views')
            .select('story_id')
            .eq('viewer_id', _currentUserId!);
        _viewedStoryIds
          ..clear()
          ..addAll((viewedRes as List).map((e) => e['story_id'].toString()));

        final blockedRes = await _supabase
            .from('blocked_users')
            .select('blocked_email')
            .eq('blocker_id', _currentUserId!);
        _blockedEmails
          ..clear()
          ..addAll((blockedRes as List).map((e) => e['blocked_email'].toString()));

        if (_currentUserEmail != null) {
          final reqRes = await _supabase
              .from('friendships')
              .select('receiver_email')
              .eq('sender_email', _currentUserEmail!);
          _sentFriendRequests
            ..clear()
            ..addAll((reqRes as List).map((e) => e['receiver_email'].toString()));
        }
      }

      if (mounted) {
        setState(() {
          _posts = List<Map<String, dynamic>>.from(postsRes);
          _stories = List<Map<String, dynamic>>.from(storiesRes);
          _suggestedUsers = List<Map<String, dynamic>>.from(profilesRes)
              .where((u) => u['email'] != _currentUserEmail)
              .toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }
  Future<void> _toggleLike(Map<String, dynamic> post) async {
    if (_isGuest) {
      _showAccountRequiredDialog('like posts');
      return;
    }
    final postId = post['id'].toString();
    final isLiked = _likedPostIds.contains(postId);
    final currentLikes = (post['likes_count'] ?? 0) as int;
    final newLikes = isLiked ? (currentLikes > 0 ? currentLikes - 1 : 0) : currentLikes + 1;
    setState(() {
      if (isLiked) {
        _likedPostIds.remove(postId);
      } else {
        _likedPostIds.add(postId);
      }
      post['likes_count'] = newLikes;
    });
    await _supabase.from('posts').update({'likes_count': newLikes}).eq('id', postId);
  }

  Future<void> _toggleSavePost(String postId) async {
    if (_isGuest || _currentUserId == null) {
      _showAccountRequiredDialog('save posts');
      return;
    }
    final isSaved = _savedPostIds.contains(postId);
    setState(() {
      if (isSaved) {
        _savedPostIds.remove(postId);
      } else {
        _savedPostIds.add(postId);
      }
    });
    if (isSaved) {
      await _supabase
          .from('saved_posts')
          .delete()
          .eq('user_id', _currentUserId!)
          .eq('post_id', postId);
    } else {
      await _supabase
          .from('saved_posts')
          .insert({'user_id': _currentUserId!, 'post_id': postId});
    }
  }

  Future<void> _sendDiamondGift(
      Map<String, dynamic> post, int diamondCount, double usdAmount) async {
    if (_isGuest || _currentUserEmail == null) {
      _showAccountRequiredDialog('send Diamonds');
      return;
    }
    final receiverEmail = (post['author_email'] ?? '').toString();
    if (receiverEmail == _currentUserEmail) {
      _showSnack('You cannot gift Diamonds to your own post.', isError: true);
      return;
    }
    try {
      final walletRes = await _supabase
          .from('wallets')
          .select()
          .eq('user_email', _currentUserEmail!)
          .maybeSingle();
      final senderBalance =
          double.tryParse((walletRes?['balance'] ?? 0).toString()) ?? 0.0;
      if (senderBalance < usdAmount) {
        _showSnack('Insufficient balance.', isError: true);
        return;
      }
      final postId = post['id'].toString();
      final updatedDiamonds =
          ((double.tryParse(post['diamonds_count']?.toString() ?? '0') ?? 0)
                  .toInt()) +
              diamondCount;
      final creatorShare = double.parse((usdAmount * 0.50).toStringAsFixed(2));
      final ownerShare = double.parse((usdAmount * 0.50).toStringAsFixed(2));

      setState(() => post['diamonds_count'] = updatedDiamonds);
      await _supabase.from('wallets').update({
        'balance': double.parse((senderBalance - usdAmount).toStringAsFixed(2))
      }).eq('user_email', _currentUserEmail!);

      if (receiverEmail.isNotEmpty) {
        final recWallet = await _supabase
            .from('wallets')
            .select()
            .eq('user_email', receiverEmail)
            .maybeSingle();
        if (recWallet == null) {
          await _supabase.from('wallets').insert({
            'user_email': receiverEmail,
            'balance': 0.00,
            'earned_diamonds': creatorShare,
          });
        } else {
          final recEarned =
              double.tryParse(recWallet['earned_diamonds']?.toString() ?? '0') ??
                  0.0;
          await _supabase.from('wallets').update({
            'earned_diamonds':
                double.parse((recEarned + creatorShare).toStringAsFixed(2))
          }).eq('user_email', receiverEmail);
        }
      }

      final ownerRes = await _supabase
          .from('owner_revenue')
          .select()
          .eq('id', 1)
          .maybeSingle();
      final prevOwnerTotal =
          double.tryParse(ownerRes?['total_earned']?.toString() ?? '0') ?? 0.0;
      await _supabase.from('owner_revenue').upsert({
        'id': 1,
        'total_earned':
            double.parse((prevOwnerTotal + ownerShare).toStringAsFixed(2))
      });
      await _supabase.from('diamond_gifts').insert({
        'post_id': postId,
        'sender_email': _currentUserEmail!,
        'receiver_email': receiverEmail,
        'diamonds': diamondCount,
        'amount_usd': usdAmount,
      });
      await _supabase
          .from('posts')
          .update({'diamonds_count': updatedDiamonds}).eq('id', postId);
      _showSnack('Sent $diamondCount Green Diamonds!');
    } catch (e) {
      _showSnack('Gift failed: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      drawer: _buildLeftDrawer(),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'nb tok',
          style: TextStyle(
            color: Color(0xFF1877F2),
            fontSize: 26,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            offset: const Offset(0, 44),
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (val) async {
              if (_isGuest && val != 'live') {
                _showAccountRequiredDialog('create content');
                return;
              }
              if (val == 'live') {
                _showGoLiveComingSoonDialog();
              } else if (val == 'post') {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CreatePostScreen()),
                );
                _loadAllData();
              } else {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StudioScreen(initialMode: val),
                  ),
                );
                _loadAllData();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'post',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.edit_square, color: Colors.green),
                  title: Text('Post'),
                ),
              ),
              PopupMenuItem(
                value: 'story',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.auto_stories, color: Colors.blue),
                  title: Text('Story'),
                ),
              ),
              PopupMenuItem(
                value: 'reel',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.movie_creation_outlined, color: Colors.purple),
                  title: Text('Reel'),
                ),
              ),
              PopupMenuItem(
                value: 'video',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.video_library_outlined, color: Colors.orange),
                  title: Text('Video'),
                ),
              ),
              PopupMenuItem(
                value: 'note',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.chat_bubble_outline, color: Colors.teal),
                  title: Text('Note'),
                ),
              ),
              PopupMenuItem(
                value: 'live',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.sensors, color: Colors.red),
                  title: Text('Live'),
                ),
              ),
            ],
            child: CircleAvatar(
              radius: 18,
              backgroundColor: Colors.grey.shade200,
              child: const Icon(Icons.add, color: Colors.black87, size: 22),
            ),
          ),
          const SizedBox(width: 8),
          _roundTopIcon(Icons.search, () {
            if (_isGuest) {
              _showAccountRequiredDialog('search people');
              return;
            }
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SocialSearchScreen()),
            );
          }),
          const SizedBox(width: 8),
          _roundTopIcon(Icons.chat_bubble, () {
            if (_isGuest) {
              _showAccountRequiredDialog('use Messenger');
              return;
            }
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MessengerInboxScreen()),
            );
          }),
          const SizedBox(width: 10),
        ],
      ),
      body: _buildCurrentTab(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTab,
        selectedItemColor: const Color(0xFF1877F2),
        unselectedItemColor: Colors.grey.shade700,
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          if (_isGuest && index != 0) {
            _showAccountRequiredDialog('access this section');
            return;
          }
          setState(() => _currentTab = index);
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.bookmark), label: 'Saved'),
          BottomNavigationBarItem(icon: Icon(Icons.notifications), label: 'Alerts'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }

  Widget _roundTopIcon(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: CircleAvatar(
        radius: 18,
        backgroundColor: Colors.grey.shade200,
            ),
    );
  }

  Widget _buildLeftDrawer() {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            const ListTile(
              title: Text(
                'NB Tok Menu',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1877F2),
                ),
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.bookmark, color: Colors.blue),
              title: const Text('Saved Posts'),
              onTap: () {
                Navigator.pop(context);
                if (_isGuest) {
                  _showAccountRequiredDialog('view saved posts');
                } else {
                  setState(() => _currentTab = 1);
                }
              },
            ),
            ListTile(
              leading: Icon(
                _isGuest ? Icons.login : Icons.logout,
                color: Colors.red,
              ),
              title: Text(_isGuest ? 'Log In / Create Account' : 'Log Out'),
              onTap: () async {
                Navigator.pop(context);
                if (!_isGuest) await _supabase.auth.signOut();
                if (mounted) {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const AuthScreen()),
                    (_) => false,
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentTab() {
    if (_currentTab == 0) return _buildFeedBody();
    if (_currentTab == 1) return _buildSavedTab();
    if (_currentTab == 2) return const AlertsNotificationsTab();
    return const ProfileScreen();
  }

  Widget _buildFeedBody() {
    final visiblePosts = _posts.where((p) {
      final pid = p['id'].toString();
      final email = (p['author_email'] ?? '').toString();
      return !_hiddenPostIds.contains(pid) && !_blockedEmails.contains(email);
    }).toList();

    return _isLoading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _loadAllData,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              cacheExtent: 1000,
              children: [
                _buildQuickCreateCard(),
                _buildStoriesRow(),
                if (_suggestedUsers.isNotEmpty) _buildPeopleYouMayKnowSection(),
                if (visiblePosts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: Text(
                        'No posts yet. Tap + above to share!',
                        style: TextStyle(color: Colors.black54),
                      ),
                    ),
                  )
                else
                  ...visiblePosts.map((post) => _buildPostCard(post)),
              ],
            ),
          );
  }

  Widget _buildQuickCreateCard() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Color(0xFF1877F2),
            child: Icon(Icons.person, color: Colors.white),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () async {
                if (_isGuest) {
                  _showAccountRequiredDialog('create a post');
                  return;
                }
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CreatePostScreen()),
                );
                _loadAllData();
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Text(
                  "What's on your mind?",
                  style: TextStyle(color: Colors.black87),
                ),
              ),
            ),
          ),
          IconButton(
            icon:
                const Icon(Icons.photo_library, color: Colors.green, size: 28),
            onPressed: () async {
              if (_isGuest) {
                _showAccountRequiredDialog('upload photos');
                return;
              }
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CreatePostScreen()),
              );
              _loadAllData();
            },
          ),
        ],
      ),
    );
  }
  Widget _buildStoriesRow() {
    final sortedStories = [..._stories]..sort((a, b) =>
        (_viewedStoryIds.contains(a['id'].toString()) ? 1 : 0)
            .compareTo(_viewedStoryIds.contains(b['id'].toString()) ? 1 : 0));
    return Column(
      children: [
        if (_activeDraft != null)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: const Color(0xFFE7F3FF),
            child: Row(
              children: [
                const Icon(Icons.edit_note, color: Color(0xFF1877F2)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'You have an unfinished draft',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final mode =
                        (_activeDraft?['mode'] ?? 'story').toString();
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StudioScreen(initialMode: mode),
                      ),
                    );
                    _loadAllData();
                  },
                  child: const Text('Continue'),
                ),
              ],
            ),
          ),
        Container(
          height: 162,
          color: Colors.white,
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: sortedStories.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return InkWell(
                  onTap: () async {
                    if (_isGuest) {
                      _showAccountRequiredDialog('create a story');
                      return;
                    }
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const StudioScreen(initialMode: 'story'),
                      ),
                    );
                    _loadAllData();
                  },
                  child: Container(
                    width: 96,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          backgroundColor: Color(0xFF1877F2),
                          child: Icon(Icons.add, color: Colors.white),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Create\nstory',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              final story = sortedStories[index - 1];
              final String storyId = story['id'].toString();
              final bool isSeen = _viewedStoryIds.contains(storyId);
              final String mediaUrl = (story['media_url'] ?? '').toString();
              return InkWell(
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StoryViewerScreen(
                        stories: sortedStories,
                        initialIndex: index - 1,
                        onStoryViewed: () {
                          if (mounted) {
                            setState(() => _viewedStoryIds.add(storyId));
                          }
                        },
                      ),
                    ),
                  );
                  _loadAllData();
                },
                child: Container(
                  width: 96,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1877F2),
                    borderRadius: BorderRadius.circular(12),
                    image: mediaUrl.isNotEmpty
                        ? DecorationImage(
                            image: NetworkImage(mediaUrl),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black26, Colors.black54],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _RotatingStoryRing(isSeen: isSeen),
                        Text(
                          (story['author_name'] ?? 'Story').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPeopleYouMayKnowSection() {
    return Container(
      color: Colors.white,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'People You May Know',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 155,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _suggestedUsers.length,
              itemBuilder: (_, i) {
                final u = _suggestedUsers[i];
                final email = (u['email'] ?? '').toString();
                final isSent = _sentFriendRequests.contains(email);
                return Container(
                  width: 130,
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircleAvatar(
                        radius: 24,
                        backgroundColor: Color(0xFF1877F2),
                        child: Icon(Icons.person, color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        (u['full_name'] ?? email).toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isSent
                              ? Colors.grey.shade300
                              : const Color(0xFF1877F2),
                          foregroundColor:
                              isSent ? Colors.black87 : Colors.white,
                          minimumSize: const Size(double.infinity, 30),
                        ),
                        onPressed: () async {
                          if (_isGuest || _currentUserEmail == null) {
                            _showAccountRequiredDialog('add friends');
                            return;
                          }
                          if (!isSent) {
                            setState(() => _sentFriendRequests.add(email));
                            await _supabase.from('friendships').insert({
                              'sender_email': _currentUserEmail!,
                              'receiver_email': email,
                              'status': 'pending',
                            });
                          }
                        },
                        child: Text(
                          isSent ? 'Requested' : 'Add Friend',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
  Widget _buildPostCard(Map<String, dynamic> post) {
    final postId = post['id'].toString();
    final isLiked = _likedPostIds.contains(postId);
    final isSaved = _savedPostIds.contains(postId);
    final likesCount = (post['likes_count'] ?? 0) as int;
    final diamondsCount = (post['diamonds_count'] ?? 0) as int;
    final imageUrl = (post['image_url'] ?? '').toString();
    final musicTitle = (post['music_title'] ?? '').toString();
    final createdAt = post['created_at'] != null
        ? timeago.format(DateTime.parse(post['created_at'].toString()))
        : 'Just now';

    return Container(
      color: Colors.white,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFF1877F2),
                child: Icon(Icons.person, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (post['author_email'] ?? 'NB Tok User').toString(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      createdAt,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.more_horiz),
                onPressed: () => setState(() => _hiddenPostIds.add(postId)),
              ),
            ],
          ),
          if (musicTitle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Chip(
                avatar: const Icon(
                  Icons.music_note,
                  size: 16,
                  color: Color(0xFF1877F2),
                ),
                label: Text(
                  musicTitle,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            (post['content'] ?? '').toString(),
            style: const TextStyle(fontSize: 15),
          ),
          if (imageUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                imageUrl,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Text('$likesCount Likes'),
              const Spacer(),
              if (diamondsCount > 0)
                Text(
                  '💎 $diamondsCount Diamonds',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.amber,
                  ),
                ),
            ],
          ),
          const Divider(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              TextButton.icon(
                onPressed: () => _toggleLike(post),
                icon: Icon(
                  isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                  color: isLiked
                      ? const Color(0xFF1877F2)
                      : Colors.grey.shade700,
                  size: 20,
                ),
                label: Text(
                  'Like',
                  style: TextStyle(
                    color: isLiked
                        ? const Color(0xFF1877F2)
                        : Colors.grey.shade700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  if (_isGuest) {
                    _showAccountRequiredDialog('comment');
                    return;
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CommentScreen(postId: postId),
                    ),
                  );
                },
                icon: Icon(
                  Icons.comment_outlined,
                  color: Colors.grey.shade700,
                  size: 20,
                ),
                label: Text(
                  'Comment',
                  style: TextStyle(color: Colors.grey.shade700),
                ),
              ),
              TextButton.icon(
                onPressed: () => _toggleSavePost(postId),
                icon: Icon(
                  isSaved ? Icons.bookmark : Icons.bookmark_border,
                  color: isSaved
                      ? const Color(0xFF1877F2)
                      : Colors.grey.shade700,
                  size: 20,
                ),
                label: Text(
                  'Save',
                  style: TextStyle(
                    color: isSaved
                        ? const Color(0xFF1877F2)
                        : Colors.grey.shade700,
                  ),
                ),
              ),
              InkWell(
                onTap: () {
                  if (_isGuest) {
                    _showAccountRequiredDialog('send Diamonds');
                    return;
                  }
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => DiamondGiftSheet(
                      receiverName:
                          (post['author_email'] ?? 'Creator').toString(),
                      onSendGift: (diamonds, usd) =>
                          _sendDiamondGift(post, diamonds, usd),
                    ),
                  );
                },
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(
                    children: [
                      Icon(Icons.diamond, color: Colors.green, size: 20),
                      SizedBox(width: 4),
                      Text(
                        'Gift',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSavedTab() {
    final savedList = _posts
        .where((p) => _savedPostIds.contains(p['id'].toString()))
        .toList();
    if (savedList.isEmpty) {
      return const Center(child: Text('No saved posts yet.'));
    }
    return ListView(children: savedList.map((p) => _buildPostCard(p)).toList());
  }
}

class _RotatingStoryRing extends StatefulWidget {
  final bool isSeen;
  const _RotatingStoryRing({required this.isSeen});

  @override
  State<_RotatingStoryRing> createState() => _RotatingStoryRingState();
}

class _RotatingStoryRingState extends State<_RotatingStoryRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    if (!widget.isSeen) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant _RotatingStoryRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSeen) {
      _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (!widget.isSeen)
            RotationTransition(
              turns: _ctrl,
              child: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    colors: [
                      Color(0xFF1877F2),
                      Color(0xFF00E5FF),
                      Color(0xFF1877F2),
                    ],
                  ),
                ),
              ),
            )
          else
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.grey.shade400, width: 2),
              ),
            ),
          const CircleAvatar(
            radius: 16,
            backgroundColor: Colors.white,
            child: Icon(Icons.person, color: Color(0xFF1877F2), size: 20),
          ),
        ],
      ),
    );
  }
}
