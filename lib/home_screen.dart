import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  Future<void> _loadDraftBanner() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('nb_tok_active_draft');
    if (mounted) {
      setState(() {
        _activeDraft = raw != null ? jsonDecode(raw) : null;
      });
    }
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
          .order('created_at', ascending: false)
          .limit(25);

      final profilesRes = await _supabase
          .from('profiles')
          .select()
          .limit(15);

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

      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnack(String msg, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), action: action),
    );
  }

  void _showAccountRequiredDialog(String actionName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Account Required'),
        content: Text('Please create an account or log in to $actionName on NB Tok.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1877F2),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const AuthScreen()),
                (route) => false,
              );
            },
            child: const Text('Create Account / Log In'),
          ),
        ],
      ),
    );
  }

  void _showGoLiveComingSoonDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.sensors, color: Colors.red),
            SizedBox(width: 8),
            Text('NB Tok Live Studio'),
          ],
        ),
        content: const Text(
          'Live Streaming is launching soon on NB Tok!\n\n'
          'Eligibility Requirement:\n'
          '• Reach 1,000 followers or verified creator status.\n'
          '• Follow NB Tok Community Guidelines.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _showSnack('You will be notified when NB Tok Live launches!');
            },
            child: const Text('Notify Me'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1877F2),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got It'),
          ),
        ],
      ),
    );
  }
  final Set<String> _giftedPostIds = {};

  Future<void> _toggleLike(Map<String, dynamic> post) async {
    if (_isGuest) {
      _showAccountRequiredDialog('like posts');
      return;
    }
    final postId = post['id'].toString();
    final int currentLikes = post['likes_count'] ?? 0;
    final bool alreadyLiked = _likedPostIds.contains(postId);
    final int newLikes = alreadyLiked
        ? (currentLikes > 0 ? currentLikes - 1 : 0)
        : currentLikes + 1;

    setState(() {
      if (alreadyLiked) {
        _likedPostIds.remove(postId);
      } else {
        _likedPostIds.add(postId);
      }
      post['likes_count'] = newLikes;
    });

    await _supabase
        .from('posts')
        .update({'likes_count': newLikes})
        .eq('id', postId);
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
      _showSnack('Removed from Saved Posts');
    } else {
      await _supabase.from('saved_posts').insert({
        'user_id': _currentUserId!,
        'post_id': postId,
      });
      _showSnack('Post saved!');
    }
  }

  Future<void> _sharePost(Map<String, dynamic> post) async {
    final postId = post['id'].toString();
    final int currentShares = post['shares_count'] ?? 0;
    setState(() => post['shares_count'] = currentShares + 1);
    await _supabase
        .from('posts')
        .update({'shares_count': currentShares + 1})
        .eq('id', postId);

    final shareText = '${post['content'] ?? ''}\n${post['image_url'] ?? post['video_url'] ?? ''}'.trim();
    Clipboard.setData(ClipboardData(text: shareText));
    _showSnack('Post copied & ready to share!');
  }

  Future<void> _deletePost(String postId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Post'),
        content: const Text('Are you sure you want to delete this post permanently?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await _supabase.from('posts').delete().eq('id', postId);
    setState(() => _posts.removeWhere((p) => p['id'].toString() == postId));
    _showSnack('Post deleted permanently');
  }

  Future<void> _blockUser(String targetEmail) async {
    if (_isGuest || _currentUserId == null) {
      _showAccountRequiredDialog('block users');
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Block User'),
        content: Text('Block $targetEmail? You will no longer see their posts.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Block', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await _supabase.from('blocked_users').insert({
      'blocker_id': _currentUserId!,
      'blocked_email': targetEmail,
    });
    setState(() => _blockedEmails.add(targetEmail));
    _showSnack('Blocked $targetEmail');
  }

  Future<void> _sendQuickFriendRequest(String targetEmail) async {
    if (_isGuest || _currentUserEmail == null) {
      _showAccountRequiredDialog('add friends');
      return;
    }
    setState(() => _sentFriendRequests.add(targetEmail));
    await _supabase.from('friendships').insert({
      'sender_email': _currentUserEmail!,
      'receiver_email': targetEmail,
      'status': 'pending',
    });
    _showSnack('Friend request sent!');
  }

  void _showFacebookPlusMenu() {
    if (_isGuest) {
      _showAccountRequiredDialog('create content');
      return;
    }
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_square, color: Colors.black87),
                title: const Text('Post', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatePostScreen()));
                  _loadAllData();
                },
              ),
              ListTile(
                leading: const Icon(Icons.auto_stories_outlined, color: Colors.blue),
                title: const Text('Story', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const StudioScreen(initialMode: 'story')));
                  _loadAllData();
                },
              ),
              ListTile(
                leading: const Icon(Icons.movie_creation_outlined, color: Colors.pink),
                title: const Text('Reel (15s–90s + Music)', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const StudioScreen(initialMode: 'reel')));
                  _loadAllData();
                },
              ),
              ListTile(
                leading: const Icon(Icons.video_library_outlined, color: Colors.green),
                title: const Text('Video (Unlimited Length)', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const StudioScreen(initialMode: 'video')));
                  _loadAllData();
                },
              ),
              ListTile(
                leading: const Icon(Icons.sensors, color: Colors.red),
                title: const Text('Live', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _showGoLiveComingSoonDialog();
                },
              ),
              ListTile(
                leading: const Icon(Icons.chat_bubble_outline, color: Colors.orange),
                title: const Text('Note', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const StudioScreen(initialMode: 'note')));
                  _loadAllData();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
  void _showPostOptionsMenu(Map<String, dynamic> post) {
    final postId = post['id'].toString();
    final authorEmail = (post['author_email'] ?? '').toString();
    final isOwnPost = !_isGuest && authorEmail == _currentUserEmail;
    final isSaved = _savedPostIds.contains(postId);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(isSaved ? Icons.bookmark : Icons.bookmark_border, color: Colors.blue),
              title: Text(isSaved ? 'Unsave Post' : 'Save Post'),
              onTap: () {
                Navigator.pop(ctx);
                _toggleSavePost(postId);
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Copy Text / Link'),
              onTap: () {
                Navigator.pop(ctx);
                final txt = '${post['content'] ?? ''}\n${post['image_url'] ?? post['video_url'] ?? ''}'.trim();
                Clipboard.setData(ClipboardData(text: txt));
                _showSnack('Copied to clipboard!');
              },
            ),
            if (isOwnPost)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Delete Post', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(ctx);
                  _deletePost(postId);
                },
              ),
            if (!isOwnPost) ...[
              ListTile(
                leading: const Icon(Icons.visibility_off_outlined),
                title: const Text('Hide Post'),
                onTap: () {
                  Navigator.pop(ctx);
                  _hidePostWithUndo(postId);
                },
              ),
              if (authorEmail.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.block, color: Colors.red),
                  title: Text('Block $authorEmail', style: const TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _blockUser(authorEmail);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.flag_outlined, color: Colors.orange),
                title: const Text('Report Post'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showSnack('Post reported to NB Tok moderators.');
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _hidePostWithUndo(String postId) {
    setState(() => _hiddenPostIds.add(postId));
    _showSnack(
      'Post hidden from your feed',
      action: SnackBarAction(
        label: 'UNDO',
        textColor: Colors.yellowAccent,
        onPressed: () {
          setState(() => _hiddenPostIds.remove(postId));
        },
      ),
    );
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
          'NB Tok',
          style: TextStyle(
            color: Color(0xFF1877F2),
            fontWeight: FontWeight.bold,
            fontSize: 24,
            letterSpacing: -0.5,
          ),
        ),
        actions: [
                    PopupMenuButton<String>(
            offset: const Offset(0, 44),
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onSelected: (val) async {
              if (_isGuest && val != 'live') {
                _showAccountRequiredDialog('create content');
                return;
              }
              if (val == 'live') {
                _showGoLiveComingSoonDialog();
              } else if (val == 'post') {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatePostScreen()));
                _loadAllData();
              } else {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => StudioScreen(initialMode: val)));
                _loadAllData();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'post', child: ListTile(dense: true, leading: Icon(Icons.edit_square, color: Colors.black87), title: Text('Post', style: TextStyle(fontWeight: FontWeight.w600)))),
              PopupMenuItem(value: 'story', child: ListTile(dense: true, leading: Icon(Icons.auto_stories, color: Colors.blue), title: Text('Story', style: TextStyle(fontWeight: FontWeight.w600)))),
              PopupMenuItem(value: 'reel', child: ListTile(dense: true, leading: Icon(Icons.movie_creation_outlined, color: Colors.pink), title: Text('Reel', style: TextStyle(fontWeight: FontWeight.w600)))),
              PopupMenuItem(value: 'video', child: ListTile(dense: true, leading: Icon(Icons.video_library_outlined, color: Colors.green), title: Text('Video', style: TextStyle(fontWeight: FontWeight.w600)))),
              PopupMenuItem(value: 'note', child: ListTile(dense: true, leading: Icon(Icons.chat_bubble_outline, color: Colors.orange), title: Text('Note', style: TextStyle(fontWeight: FontWeight.w600)))),
              PopupMenuItem(value: 'live', child: ListTile(dense: true, leading: Icon(Icons.sensors, color: Colors.red), title: Text('Live', style: TextStyle(fontWeight: FontWeight.w600)))),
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
            Navigator.push(context, MaterialPageRoute(builder: (_) => const SocialSearchScreen()));
          }),
          const SizedBox(width: 8),
          _roundTopIcon(Icons.chat_bubble, () {
            if (_isGuest) {
              _showAccountRequiredDialog('use Messenger');
              return;
            }
            Navigator.push(context, MaterialPageRoute(builder: (_) => const MessengerInboxScreen()));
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
        child: Icon(icon, color: Colors.black87, size: 20),
      ),
    );
  }

  Widget _buildLeftDrawer() {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            const ListTile(
              title: Text('NB Tok Menu',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1877F2))),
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
              leading: const Icon(Icons.person, color: Colors.teal),
              title: const Text('My Profile & Settings'),
              onTap: () {
                Navigator.pop(context);
                if (_isGuest) {
                  _showAccountRequiredDialog('view profile');
                } else {
                  setState(() => _currentTab = 3);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.sensors, color: Colors.red),
              title: const Text('Go Live'),
              onTap: () {
                Navigator.pop(context);
                _showGoLiveComingSoonDialog();
              },
            ),
            if (_currentUserEmail == 'susanarasaili@gmail.com')
              ListTile(
                leading: const Icon(Icons.admin_panel_settings, color: Colors.amber),
                title: const Text('Owner Revenue Panel',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
                onTap: () async {
                  Navigator.pop(context);
                  final rev = await _supabase.from('owner_revenue').select().eq('id', 1).maybeSingle();
                  final total = double.tryParse((rev?['total_earned'] ?? 0).toString()) ?? 0.0;
                  if (mounted) {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('👑 NB Tok Owner Revenue'),
                        content: Text(
                            'Total Platform Earnings: \$${total.toStringAsFixed(2)}\n\nAll diamond purchases & 50% creator commissions are safely recorded here.'),
                        actions: [
                          ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
                        ],
                      ),
                    );
                  }
                },
              ),
            const Spacer(),
            ListTile(
              leading: Icon(_isGuest ? Icons.login : Icons.logout, color: Colors.red),
              title: Text(_isGuest ? 'Log In / Create Account' : 'Log Out'),
              onTap: () async {
                Navigator.pop(context);
                if (!_isGuest) await _supabase.auth.signOut();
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
    );
  }
  Future<void> _openDiamondGiftSheet(Map<String, dynamic> post) async {
    if (_isGuest || _currentUserEmail == null) {
      _showAccountRequiredDialog('send Diamonds');
      return;
    }
    final receiverEmail = (post['author_email'] ?? '').toString();

    final walletRes = await _supabase
        .from('wallets')
        .select()
        .eq('user_email', _currentUserEmail!)
        .maybeSingle();

    double currentBalance = 0.00;
    double earnedDiamonds = 0.00;
    if (walletRes == null) {
      await _supabase.from('wallets').insert({
        'user_email': _currentUserEmail!,
        'balance': 0.00,
        'earned_diamonds': 0.00,
      });
    } else {
      currentBalance = double.tryParse(walletRes['balance'].toString()) ?? 0.00;
      earnedDiamonds = double.tryParse(walletRes['earned_diamonds'].toString()) ?? 0.00;
    }

    final List<Map<String, dynamic>> diamondPackages = [
      {'diamonds': 1, 'usd': 0.01},
      {'diamonds': 2, 'usd': 0.02},
      {'diamonds': 3, 'usd': 0.03},
      {'diamonds': 4, 'usd': 0.04},
      {'diamonds': 5, 'usd': 0.05},
      {'diamonds': 8, 'usd': 0.10},
      {'diamonds': 10, 'usd': 0.15},
      {'diamonds': 12, 'usd': 0.20},
      {'diamonds': 15, 'usd': 0.30},
      {'diamonds': 20, 'usd': 0.50},
      {'diamonds': 25, 'usd': 1.00},
      {'diamonds': 30, 'usd': 2.00},
      {'diamonds': 40, 'usd': 5.00},
      {'diamonds': 50, 'usd': 10.00},
      {'diamonds': 60, 'usd': 15.00},
      {'diamonds': 70, 'usd': 20.00},
      {'diamonds': 80, 'usd': 30.00},
      {'diamonds': 90, 'usd': 40.00},
      {'diamonds': 100, 'usd': 50.00},
      {'diamonds': 200, 'usd': 75.00},
      {'diamonds': 500, 'usd': 100.00},
      {'diamonds': 650, 'usd': 125.00},
      {'diamonds': 800, 'usd': 150.00},
      {'diamonds': 1000, 'usd': 200.00},
    ];

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.grey.shade900,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.76,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.diamond, color: Colors.greenAccent, size: 24),
                      SizedBox(width: 6),
                      Text(
                        'NB Tok Diamond Vault',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openGlobalCountryDiamondStore(currentBalance);
                    },
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Buy Diamonds', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.greenAccent.withOpacity(0.4)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text(
                      'Wallet: \$${currentBalance.toStringAsFixed(2)}',
                      style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    Text(
                      'Earned: \$${earnedDiamonds.toStringAsFixed(2)}',
                      style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: GridView.builder(
                  itemCount: diamondPackages.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    childAspectRatio: 0.92,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemBuilder: (context, index) {
                    final pkg = diamondPackages[index];
                    final int dCount = pkg['diamonds'] as int;
                    final double usdAmt = (pkg['usd'] as num).toDouble();
                    return InkWell(
                      onTap: () async {
                        Navigator.pop(ctx);
                        await _sendDiamondGift(post, receiverEmail, dCount, usdAmt, currentBalance);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.greenAccent.withOpacity(0.5)),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.diamond, color: Colors.greenAccent, size: 24),
                            const SizedBox(height: 3),
                            Text(
                              '$dCount',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                            Text(
                              '\$${usdAmt.toStringAsFixed(2)}',
                              style: const TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  void _openGlobalCountryDiamondStore(double currentBalance) {
    final all194Countries = [
      'Afghanistan', 'Albania', 'Algeria', 'Andorra', 'Angola', 'Antigua and Barbuda', 'Argentina', 'Armenia',
      'Australia', 'Austria', 'Azerbaijan', 'Bahamas', 'Bahrain', 'Bangladesh', 'Barbados', 'Belarus', 'Belgium',
      'Belize', 'Benin', 'Bhutan', 'Bolivia', 'Bosnia and Herzegovina', 'Botswana', 'Brazil', 'Brunei', 'Bulgaria',
      'Burkina Faso', 'Burundi', 'Cabo Verde', 'Cambodia', 'Cameroon', 'Canada', 'Central African Republic', 'Chad',
      'Chile', 'China', 'Colombia', 'Comoros', 'Congo', 'Costa Rica', 'Croatia', 'Cuba', 'Cyprus', 'Czech Republic',
      'Denmark', 'Djibouti', 'Dominica', 'Dominican Republic', 'Ecuador', 'Egypt', 'El Salvador', 'Equatorial Guinea',
      'Eritrea', 'Estonia', 'Eswatini', 'Ethiopia', 'Fiji', 'Finland', 'France', 'Gabon', 'Gambia', 'Georgia',
      'Germany', 'Ghana', 'Greece', 'Grenada', 'Guatemala', 'Guinea', 'Guinea-Bissau', 'Guyana', 'Haiti', 'Honduras',
      'Hungary', 'Iceland', 'India', 'Indonesia', 'Iran', 'Iraq', 'Ireland', 'Israel', 'Italy', 'Jamaica', 'Japan',
      'Jordan', 'Kazakhstan', 'Kenya', 'Kiribati', 'Kuwait', 'Kyrgyzstan', 'Laos', 'Latvia', 'Lebanon', 'Lesotho',
      'Liberia', 'Libya', 'Liechtenstein', 'Lithuania', 'Luxembourg', 'Madagascar', 'Malawi', 'Malaysia', 'Maldives',
      'Mali', 'Malta', 'Marshall Islands', 'Mauritania', 'Mauritius', 'Mexico', 'Micronesia', 'Moldova', 'Monaco',
      'Mongolia', 'Montenegro', 'Morocco', 'Mozambique', 'Myanmar', 'Namibia', 'Nauru', 'Nepal', 'Netherlands',
      'New Zealand', 'Nicaragua', 'Niger', 'Nigeria', 'North Korea', 'North Macedonia', 'Norway', 'Oman', 'Pakistan',
      'Palau', 'Palestine', 'Panama', 'Papua New Guinea', 'Paraguay', 'Peru', 'Philippines', 'Poland', 'Portugal',
      'Qatar', 'Romania', 'Russia', 'Rwanda', 'Saint Kitts and Nevis', 'Saint Lucia', 'Saint Vincent', 'Samoa',
      'San Marino', 'Sao Tome and Principe', 'Saudi Arabia', 'Senegal', 'Serbia', 'Seychelles', 'Sierra Leone',
      'Singapore', 'Slovakia', 'Slovenia', 'Solomon Islands', 'Somalia', 'South Africa', 'South Korea', 'South Sudan',
      'Spain', 'Sri Lanka', 'Sudan', 'Suriname', 'Sweden', 'Switzerland', 'Syria', 'Tajikistan', 'Tanzania',
      'Thailand', 'Timor-Leste', 'Togo', 'Tonga', 'Trinidad and Tobago', 'Tunisia', 'Turkey', 'Turkmenistan', 'Tuvalu',
      'Uganda', 'Ukraine', 'United Arab Emirates', 'United Kingdom', 'United States', 'Uruguay', 'Uzbekistan',
      'Vanuatu', 'Vatican City', 'Venezuela', 'Vietnam', 'Yemen', 'Zambia', 'Zimbabwe'
    ];

    List<String> getBanksForCountry(String country) {
      if (country == 'Nepal') {
        return [
          'Rastriya Banijya Bank (Govt)',
          'Nepal Bank Limited (Govt)',
          'Agricultural Development Bank (Govt)',
          'Nabil Bank',
          'NIC Asia Bank',
          'Global IME Bank',
          'Nepal Investment Mega Bank (NIMB)',
          'Prabhu Bank',
          'Siddhartha Bank',
          'Laxmi Sunrise Bank',
          'Himalayan Bank',
          'Everest Bank',
          'Standard Chartered Bank Nepal',
          'Kumari Bank',
          'Sanima Bank',
          'Machhapuchchhre Bank',
          'Citizens Bank International',
          'Prime Commercial Bank',
          'NMB Bank',
          'Nepal SBI Bank',
          'ConnectIPS / eSewa / Khalti',
        ];
      }
      return [
        '$country National Bank / Official Wire',
        'Visa / Mastercard Debit & Credit Card',
        'Apple Pay / Google Pay',
        'PayPal Global',
        'International IBAN / SWIFT Transfer',
      ];
    }

    String selectedCountry = 'Nepal';
    List<String> currentBanks = getBanksForCountry(selectedCountry);
    String selectedBank = currentBanks.first;
    double selectedAmount = 10.0;
    final buyPacks = [1.0, 5.0, 10.0, 50.0, 100.0, 200.0];
    final searchCountryCtrl = TextEditingController();
    final accountCtrl = TextEditingController();
    final mobileCtrl = TextEditingController();
    final holderCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final filteredCountries = all194Countries
              .where((c) => c.toLowerCase().contains(searchCountryCtrl.text.trim().toLowerCase()))
              .toList();

          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.85,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.public, color: Colors.green, size: 26),
                        SizedBox(width: 8),
                        Text('Buy NB Diamonds (194 Countries)',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    Text('Current Wallet: \$${currentBalance.toStringAsFixed(2)}',
                        style: const TextStyle(color: Colors.black54)),
                    const Divider(height: 18),
                    const Text('1. Search & Select Country (194 Countries)',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: searchCountryCtrl,
                      onChanged: (_) => setModalState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search any of 194 countries...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 42,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: filteredCountries.length,
                        itemBuilder: (context, idx) {
                          final c = filteredCountries[idx];
                          final isSel = c == selectedCountry;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(c),
                              selected: isSel,
                              selectedColor: const Color(0xFF1877F2),
                              labelStyle: TextStyle(color: isSel ? Colors.white : Colors.black),
                              onSelected: (_) {
                                setModalState(() {
                                  selectedCountry = c;
                                  currentBanks = getBanksForCountry(c);
                                  selectedBank = currentBanks.first;
                                });
                              },
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('2. Official Bank / Card ($selectedCountry)',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value: selectedBank,
                      isExpanded: true,
                      decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                      items: currentBanks.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                      onChanged: (v) => setModalState(() => selectedBank = v!),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: accountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Bank Account Number / IBAN / Card Number *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: mobileCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Registered Bank Mobile Number *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: holderCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Account / Card Holder Full Name *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('3. Select Amount (\$)', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: buyPacks.map((amt) {
                        final isSel = selectedAmount == amt;
                        return ChoiceChip(
                          label: Text('\$${amt.toStringAsFixed(0)}'),
                          selected: isSel,
                          selectedColor: Colors.green,
                          labelStyle: TextStyle(color: isSel ? Colors.white : Colors.black),
                          onSelected: (_) => setModalState(() => selectedAmount = amt),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade700,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.lock),
                        label: Text('Submit Request (\$${selectedAmount.toStringAsFixed(2)})'),
                        onPressed: () async {
                          if (accountCtrl.text.trim().isEmpty ||
                              mobileCtrl.text.trim().isEmpty ||
                              holderCtrl.text.trim().isEmpty) {
                            _showSnack('Please fill Account Number, Registered Mobile, and Full Name.');
                            return;
                          }
                          Navigator.pop(ctx);
                          final updatedBal = double.parse((currentBalance + selectedAmount).toStringAsFixed(2));
                          await _supabase.from('wallets').upsert({
                            'user_email': _currentUserEmail!,
                            'balance': updatedBal,
                          });

                          final ownerRes = await _supabase.from('owner_revenue').select().eq('id', 1).maybeSingle();
                          final double prevOwner = double.tryParse((ownerRes?['total_earned'] ?? 0).toString()) ?? 0.0;
                          await _supabase.from('owner_revenue').upsert({
                            'id': 1,
                            'total_earned': double.parse((prevOwner + selectedAmount).toStringAsFixed(2)),
                          });

                          if (mounted) {
                            showDialog(
                              context: context,
                              builder: (dCtx) => AlertDialog(
                                title: const Row(
                                  children: [
                                    Icon(Icons.check_circle, color: Colors.green),
                                    SizedBox(width: 8),
                                    Text('Purchase Request Confirmed!'),
                                  ],
                                ),
                                content: Text(
                                  'Bank: $selectedBank ($selectedCountry)\n'
                                  'Amount: \$${selectedAmount.toStringAsFixed(2)}\n\n'
                                  'Your Diamonds are credited to your Creator Wallet (bank sync: 4–5 mins). You can now send Green Diamonds in 2–3 seconds!',
                                ),
                                actions: [
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                                    onPressed: () => Navigator.pop(dCtx),
                                    child: const Text('Great!'),
                                  ),
                                ],
                              ),
                            );
                          }
                        },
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

  Future<void> _sendDiamondGift(
    Map<String, dynamic> post,
    String receiverEmail,
    int diamondCount,
    double usdAmount,
    double senderBalance,
  ) async {
    if (senderBalance < usdAmount) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.diamond_outlined, color: Colors.orange),
              SizedBox(width: 8),
              Text('Buy Diamonds Required'),
            ],
          ),
          content: Text(
            'You need $diamondCount Diamonds (\$${usdAmount.toStringAsFixed(2)}), but your wallet has \$${senderBalance.toStringAsFixed(2)}.\n\n'
            'Select your country and bank to buy diamonds first!',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
              onPressed: () {
                Navigator.pop(ctx);
                _openGlobalCountryDiamondStore(senderBalance);
              },
              icon: const Icon(Icons.shopping_cart),
              label: const Text('Buy Diamonds'),
            ),
          ],
        ),
      );
      return;
    }

    final postId = post['id'].toString();
    final int prevDiamonds = (double.tryParse((post['diamonds_count'] ?? 0).toString()) ?? 0).toInt();
    final int updatedDiamonds = prevDiamonds + diamondCount;

    final double creatorShare = double.parse((usdAmount * 0.50).toStringAsFixed(2));
    final double ownerShare = double.parse((usdAmount * 0.50).toStringAsFixed(2));

    setState(() {
      _giftedPostIds.add(postId);
      post['diamonds_count'] = updatedDiamonds;
    });

    await _supabase
        .from('wallets')
        .update({'balance': double.parse((senderBalance - usdAmount).toStringAsFixed(2))})
        .eq('user_email', _currentUserEmail!);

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
        final recEarned = double.tryParse(recWallet['earned_diamonds'].toString()) ?? 0.0;
        await _supabase.from('wallets').update({
          'earned_diamonds': double.parse((recEarned + creatorShare).toStringAsFixed(2)),
        }).eq('user_email', receiverEmail);
      }
    }

    final ownerRes = await _supabase.from('owner_revenue').select().eq('id', 1).maybeSingle();
    final double prevOwnerTotal = double.tryParse((ownerRes?['total_earned'] ?? 0).toString()) ?? 0.0;
    await _supabase.from('owner_revenue').upsert({
      'id': 1,
      'total_earned': double.parse((prevOwnerTotal + ownerShare).toStringAsFixed(2)),
    });

    await _supabase.from('diamond_gifts').insert({
      'post_id': postId,
      'sender_email': _currentUserEmail!,
      'receiver_email': receiverEmail,
      'amount': usdAmount,
      'creator_share': creatorShare,
      'owner_commission': ownerShare,
    });

    await _supabase
        .from('posts')
        .update({'diamonds_count': updatedDiamonds})
        .eq('id', postId);

    _showSnack('Sent $diamondCount Green Diamonds in 2s!');
  }
  Widget _buildCurrentTab() {
    if (_currentTab == 0) return _buildFeedBody();
    if (_currentTab == 1) return _buildSavedTab();
    if (_currentTab == 2) return const AlertsNotificationsTab();
    return const ProfileScreen();
  }

  Widget _buildFeedBody() {
    final visiblePosts = _posts.where((p) {
      final id = p['id'].toString();
      final email = (p['author_email'] ?? '').toString();
      return !_hiddenPostIds.contains(id) && !_blockedEmails.contains(email);
    }).toList();

    return _isLoading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _loadAllData,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              cacheExtent: 1000,
              children: [
                _buildQuickCreateCard(),
                _buildStoriesRow(),
                if (_suggestedUsers.isNotEmpty) _buildPeopleYouMayKnowSection(),
                if (visiblePosts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: Text('No posts yet. Tap + above to share!')),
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
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatePostScreen()));
                _loadAllData();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Text("What's on your mind?", style: TextStyle(color: Colors.black87)),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.photo_library, color: Colors.green, size: 28),
            onPressed: () async {
              if (_isGuest) {
                _showAccountRequiredDialog('upload photos');
                return;
              }
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatePostScreen()));
              _loadAllData();
            },
          ),
        ],
      ),
    );
  }

    Widget _buildStoriesRow() {
    final sortedStories = [..._stories]..sort((a, b) {
        final aSeen = _viewedStoryIds.contains(a['id'].toString()) ? 1 : 0;
        final bSeen = _viewedStoryIds.contains(b['id'].toString()) ? 1 : 0;
        return aSeen.compareTo(bSeen);
      });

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
                  child: Text('You have an unfinished draft',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ),
                TextButton(
                  onPressed: () async {
                    final mode = (_activeDraft?['mode'] ?? 'story').toString();
                    await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => StudioScreen(initialMode: mode)));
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
                                const StudioScreen(initialMode: 'story')));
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
                            child: Icon(Icons.add, color: Colors.white)),
                        SizedBox(height: 8),
                        Text('Create\nstory',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12)),
                      ],
                    ),
                  ),
                );
              }

              final story = sortedStories[index - 1];
              final storyId = story['id'].toString();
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
                            image: NetworkImage(mediaUrl), fit: BoxFit.cover)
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
                              fontSize: 11),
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
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('People You May Know', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          SizedBox(
            height: 150,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _suggestedUsers.length,
              itemBuilder: (context, index) {
                final u = _suggestedUsers[index];
                final email = (u['email'] ?? '').toString();
                final name = (u['full_name'] ?? email).toString();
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
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: double.infinity,
                        height: 30,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isSent ? Colors.grey : const Color(0xFF1877F2),
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: isSent ? null : () => _sendQuickFriendRequest(email),
                          child: Text(isSent ? 'Requested' : 'Add Friend', style: const TextStyle(fontSize: 12)),
                        ),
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
  }

  Widget _buildPostCard(Map<String, dynamic> post) {
    final postId = post['id'].toString();
    final likes = post['likes_count'] ?? 0;
    final shares = post['shares_count'] ?? 0;
    final diamonds = post['diamonds_count'] ?? 0;
    final imageUrl = post['image_url'];
    final videoUrl = post['video_url'];
    final musicTitle = post['music_title'];
    final isLiked = _likedPostIds.contains(postId);
    final isSaved = _savedPostIds.contains(postId);
    final isGifted = _giftedPostIds.contains(postId);

    return Card(
      margin: const EdgeInsets.only(top: 8),
      color: Colors.white,
      elevation: 0.4,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 6),
            child: Row(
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
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      if (musicTitle != null && musicTitle.toString().isNotEmpty)
                        Row(
                          children: [
                            const Icon(Icons.music_note, size: 13, color: Colors.pinkAccent),
                            Expanded(
                              child: Text(
                                musicTitle.toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, color: Colors.black54),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.more_horiz),
                  onPressed: () => _showPostOptionsMenu(post),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => _hidePostWithUndo(postId),
                ),
              ],
            ),
          ),
          if ((post['content'] ?? '').toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(post['content'].toString(), style: const TextStyle(fontSize: 15)),
            ),
          if (imageUrl != null && imageUrl.toString().isNotEmpty)
            Image.network(imageUrl, width: double.infinity, fit: BoxFit.cover),
          if (videoUrl != null && videoUrl.toString().isNotEmpty)
            Container(
              height: 240,
              width: double.infinity,
              color: Colors.black,
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.play_circle_fill, color: Colors.white, size: 58),
                    SizedBox(height: 6),
                    Text('NB Tok Video / Reel', style: TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: () => _toggleLike(post),
                  icon: Icon(
                    isLiked ? Icons.thumb_up : Icons.thumb_up_alt_outlined,
                    size: 20,
                    color: isLiked ? const Color(0xFF1877F2) : Colors.black87,
                  ),
                  label: Text('$likes', style: const TextStyle(color: Colors.black87)),
                ),
                TextButton.icon(
                  onPressed: () {
                    if (_isGuest) {
                      _showAccountRequiredDialog('comment on posts');
                      return;
                    }
                    Navigator.push(context, MaterialPageRoute(builder: (_) => CommentScreen(postId: postId)));
                  },
                  icon: const Icon(Icons.chat_bubble_outline, size: 20, color: Colors.black87),
                  label: const Text('Comment', style: TextStyle(color: Colors.black87)),
                ),
                TextButton.icon(
                  onPressed: () => _sharePost(post),
                  icon: const Icon(Icons.reply, size: 22, color: Colors.black87),
                  label: Text('$shares', style: const TextStyle(color: Colors.black87)),
                ),
                IconButton(
                  onPressed: () => _toggleSavePost(postId),
                  icon: Icon(
                    isSaved ? Icons.bookmark : Icons.bookmark_border,
                    color: isSaved ? const Color(0xFF1877F2) : Colors.black87,
                  ),
                ),
                               SparklingDiamondButton(
                          postId: postId,
                          creatorId: (post['user_id'] ?? '').toString(),
                          initialSent: isGifted,
                        ),
                      ],
                    ),
                  ),
     
            
          InkWell(
            onTap: () {
              if (_isGuest) {
                _showAccountRequiredDialog('write a comment');
                return;
              }
              Navigator.push(context, MaterialPageRoute(builder: (_) => CommentScreen(postId: postId)));
            },
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                children: [
                  Icon(Icons.person_outline, size: 18, color: Colors.grey),
                  SizedBox(width: 8),
                  Text('Write a comment...', style: TextStyle(color: Colors.black54, fontSize: 13)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavedTab() {
    final savedList = _posts.where((p) => _savedPostIds.contains(p['id'].toString())).toList();
    if (savedList.isEmpty) {
      return const Center(child: Text('No saved posts yet. Tap the bookmark icon on any post!'));
    }
    return ListView.builder(
      itemCount: savedList.length,
      itemBuilder: (context, index) => _buildPostCard(savedList[index]),
    );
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
    _ctrl =
        AnimationController(vsync: this, duration: const Duration(seconds: 4));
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
                      Color(0xFF1877F2)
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
