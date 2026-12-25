import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'auth_screen.dart';
import 'create_post_screen.dart';
import 'comment_screen.dart';
import 'studio_screen.dart';
import 'profile_screen.dart';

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

  bool get _isGuest => _supabase.auth.currentSession == null;

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final res = await _supabase
          .from('posts')
          .select()
          .order('created_at', ascending: false);
      if (mounted) {
        setState(() {
          _posts = List<Map<String, dynamic>>.from(res);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _requireLogin(String action) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Login Required'),
        content: Text('Please log in to $action.'),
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

  Future<void> _toggleLike(Map<String, dynamic> post) async {
    if (_isGuest) {
      _requireLogin('like posts');
      return;
    }
    final postId = post['id'].toString();
    final isLiked = _likedPostIds.contains(postId);
    final current = int.tryParse((post['likes_count'] ?? 0).toString()) ?? 0;
    final updated = isLiked ? (current > 0 ? current - 1 : 0) : current + 1;
    setState(() {
      if (isLiked) {
        _likedPostIds.remove(postId);
      } else {
        _likedPostIds.add(postId);
      }
      post['likes_count'] = updated;
    });
    await _supabase.from('posts').update({'likes_count': updated}).eq('id', postId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: const Text(
          'nb tok',
          style: TextStyle(
            color: Color(0xFF1877F2),
            fontSize: 26,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle, color: Color(0xFF1877F2), size: 28),
            onPressed: () async {
              if (_isGuest) {
                _requireLogin('create a post');
                return;
              }
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CreatePostScreen()),
              );
              _loadPosts();
            },
          ),
          IconButton(
            icon: const Icon(Icons.movie_creation, color: Colors.purple, size: 26),
            onPressed: () async {
              if (_isGuest) {
                _requireLogin('open Studio');
                return;
              }
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const StudioScreen(initialMode: 'reel'),
                ),
              );
              _loadPosts();
            },
          ),
        ],
      ),
      body: _currentTab == 0 ? _buildFeed() : const ProfileScreen(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTab,
        selectedItemColor: const Color(0xFF1877F2),
        onTap: (idx) {
          if (_isGuest && idx == 1) {
            _requireLogin('view Profile');
            return;
          }
          setState(() => _currentTab = idx);
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }

  Widget _buildFeed() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _loadPosts,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _posts.isEmpty ? 1 : _posts.length,
        itemBuilder: (context, index) {
          if (_posts.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: Text('No posts yet. Tap + above to share!')),
            );
          }
          return _buildPostCard(_posts[index]);
        },
      ),
    );
  }

  Widget _buildPostCard(Map<String, dynamic> post) {
    final postId = post['id'].toString();
    final isLiked = _likedPostIds.contains(postId);
    final likes = int.tryParse((post['likes_count'] ?? 0).toString()) ?? 0;
    final imageUrl = (post['image_url'] ?? '').toString();
    final timeText = post['created_at'] != null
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (post['author_email'] ?? 'NB Tok Creator').toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(timeText, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text((post['content'] ?? '').toString()),
          if (imageUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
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
                  isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                  color: isLiked ? const Color(0xFF1877F2) : Colors.grey,
                ),
                label: Text('$likes Likes'),
              ),
              TextButton.icon(
                onPressed: () {
                  if (_isGuest) {
                    _requireLogin('comment');
                    return;
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => CommentScreen(postId: postId)),
                  );
                },
                icon: const Icon(Icons.comment_outlined, color: Colors.grey),
                label: const Text('Comment'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
