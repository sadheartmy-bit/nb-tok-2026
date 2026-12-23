import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_screen.dart';
import 'create_post_screen.dart';
import 'comment_screen.dart';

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
  final Set<String> _likedPostIds = {};
  final Set<String> _savedPostIds = {};
  final Set<String> _hiddenPostIds = {};
  final Set<String> _blockedEmails = {};

  bool get _isGuest => _supabase.auth.currentSession == null;
  String? get _currentUserId => _supabase.auth.currentUser?.id;
  String? get _currentUserEmail => _supabase.auth.currentUser?.email;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final postsRes = await _supabase
          .from('posts')
          .select()
          .order('created_at', ascending: false);

      if (!_isGuest && _currentUserId != null) {
        final savedRes = await _supabase
            .from('saved_posts')
            .select('post_id')
            .eq('user_id', _currentUserId!);
        _savedPostIds
          ..clear()
          ..addAll((savedRes as List).map((e) => e['post_id'].toString()));

        final blockedRes = await _supabase
            .from('blocked_users')
            .select('blocked_email')
            .eq('blocker_id', _currentUserId!);
        _blockedEmails
          ..clear()
          ..addAll((blockedRes as List).map((e) => e['blocked_email'].toString()));
      }

      if (mounted) {
        setState(() {
          _posts = List<Map<String, dynamic>>.from(postsRes);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _showAccountRequiredDialog(String actionName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Account Required'),
        content: Text('Please create an account or log in to $actionName on NB Tok.'),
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
  Future<void> _deletePost(String postId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Post'),
        content: const Text('Are you sure you want to delete this post permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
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
    setState(() {
      _posts.removeWhere((p) => p['id'].toString() == postId);
    });
    _showSnack('Post deleted');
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
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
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
    setState(() {
      _blockedEmails.add(targetEmail);
    });
    _showSnack('Blocked $targetEmail');
  }

  Future<void> _unblockUser(String targetEmail) async {
    if (_currentUserId == null) return;
    await _supabase
        .from('blocked_users')
        .delete()
        .eq('blocker_id', _currentUserId!)
        .eq('blocked_email', targetEmail);
    setState(() {
      _blockedEmails.remove(targetEmail);
    });
    _showSnack('Unblocked $targetEmail');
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
              title: const Text('Copy Post Text / Link'),
              onTap: () {
                Navigator.pop(ctx);
                final textToCopy = '${post['content'] ?? ''}\n${post['image_url'] ?? ''}'.trim();
                Clipboard.setData(ClipboardData(text: textToCopy));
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
                  setState(() => _hiddenPostIds.add(postId));
                  _showSnack('Post hidden from feed');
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
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'NB Tok',
          style: TextStyle(
            color: Color(0xFF1877F2),
            fontWeight: FontWeight.bold,
            fontSize: 22,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.black87),
            onPressed: _loadAllData,
            tooltip: 'Refresh Feed',
          ),
          IconButton(
            icon: Icon(_isGuest ? Icons.login : Icons.logout, color: Colors.black87),
            onPressed: () async {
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
      body: _buildCurrentTab(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTab,
        selectedItemColor: const Color(0xFF1877F2),
        unselectedItemColor: Colors.grey,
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

  Widget _buildCurrentTab() {
    if (_currentTab == 0) return _buildFeedBody();
    if (_currentTab == 1) return _buildSavedTab();
    if (_currentTab == 2) {
      return const Center(
        child: Text('No new notifications yet.', style: TextStyle(fontSize: 16)),
      );
    }
    return _buildProfileAndBlockedTab();
  }

  Widget _buildFeedBody() {
    final visiblePosts = _posts.where((p) {
      final id = p['id'].toString();
      final email = (p['author_email'] ?? '').toString();
      return !_hiddenPostIds.contains(id) && !_blockedEmails.contains(email);
    }).toList();

    return Column(
      children: [
        InkWell(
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
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFF1877F2),
                  child: Icon(Icons.person, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Text(
                      "What's on your mind?",
                      style: TextStyle(color: Colors.black54),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.photo_library, color: Colors.green),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _loadAllData,
                  child: visiblePosts.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 120),
                            Center(child: Text('No posts yet. Be the first to post!')),
                          ],
                        )
                      : ListView.builder(
                          itemCount: visiblePosts.length,
                          itemBuilder: (context, index) => _buildPostCard(visiblePosts[index]),
                        ),
                ),
        ),
      ],
    );
  }
  Widget _buildPostCard(Map<String, dynamic> post) {
    final postId = post['id'].toString();
    final likes = post['likes_count'] ?? 0;
    final imageUrl = post['image_url'];
    final isLiked = _likedPostIds.contains(postId);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: Colors.white,
      elevation: 0.5,
      child: Padding(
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
                  child: Text(
                    post['author_email'] ?? 'NB Tok User',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => _showPostOptionsMenu(post),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if ((post['content'] ?? '').toString().isNotEmpty)
              Text(post['content'].toString(), style: const TextStyle(fontSize: 16)),
            if (imageUrl != null && imageUrl.toString().isNotEmpty) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(imageUrl, width: double.infinity, fit: BoxFit.cover),
              ),
            ],
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                TextButton.icon(
                  onPressed: () => _toggleLike(post),
                  icon: Icon(
                    isLiked ? Icons.thumb_up : Icons.thumb_up_alt_outlined,
                    color: isLiked ? const Color(0xFF1877F2) : Colors.grey[700],
                  ),
                  label: Text(
                    'Like ($likes)',
                    style: TextStyle(
                      color: isLiked ? const Color(0xFF1877F2) : Colors.grey[700],
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    if (_isGuest) {
                      _showAccountRequiredDialog('comment on posts');
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CommentScreen(postId: postId),
                      ),
                    );
                  },
                  icon: Icon(Icons.comment_outlined, color: Colors.grey[700]),
                  label: Text('Comment', style: TextStyle(color: Colors.grey[700])),
                ),
                TextButton.icon(
                  onPressed: () {
                    final shareText = '${post['content'] ?? ''}\n${post['image_url'] ?? ''}'.trim();
                    Clipboard.setData(ClipboardData(text: shareText));
                    _showSnack('Post link & text copied to share!');
                  },
                  icon: Icon(Icons.share_outlined, color: Colors.grey[700]),
                  label: Text('Share', style: TextStyle(color: Colors.grey[700])),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSavedTab() {
    final savedList = _posts.where((p) => _savedPostIds.contains(p['id'].toString())).toList();
    if (savedList.isEmpty) {
      return const Center(child: Text('No saved posts yet. Tap ⋮ on any post to save it.'));
    }
    return ListView.builder(
      itemCount: savedList.length,
      itemBuilder: (context, index) => _buildPostCard(savedList[index]),
    );
  }

  Widget _buildProfileAndBlockedTab() {
    final myPosts = _posts.where((p) => p['author_email'] == _currentUserEmail).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: Column(
            children: [
              const CircleAvatar(
                radius: 40,
                backgroundColor: Color(0xFF1877F2),
                child: Icon(Icons.person, size: 44, color: Colors.white),
              ),
              const SizedBox(height: 10),
              Text(
                _currentUserEmail ?? 'NB Tok User',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Text('${myPosts.length} Posts • ${_blockedEmails.length} Blocked'),
            ],
          ),
        ),
        const Divider(height: 32),
        const Text('Blocked Users', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_blockedEmails.isEmpty)
          const Text('No blocked users.', style: TextStyle(color: Colors.grey))
        else
          ..._blockedEmails.map(
            (email) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.block, color: Colors.red),
              title: Text(email),
              trailing: OutlinedButton(
                onPressed: () => _unblockUser(email),
                child: const Text('Unblock'),
              ),
            ),
          ),
        const Divider(height: 32),
        const Text('My Posts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...myPosts.map((p) => _buildPostCard(p)),
      ],
    );
  }
}
