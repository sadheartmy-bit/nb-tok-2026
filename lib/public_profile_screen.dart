import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PublicProfileScreen extends StatefulWidget {
  final String userId;
  final Map<String, dynamic>? initialProfile;

  const PublicProfileScreen({
    super.key,
    required this.userId,
    this.initialProfile,
  });

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _posts = [];
  bool _isLoading = true;

  int _followersCount = 0;
  int _followingCount = 0;
  int _friendsCount = 0;

  bool _isFollowing = false;
  String _friendStatus = 'none'; // none, sent, received, accepted
  String? _requestId;
  bool _actionBusy = false;

  String get _myId => _supabase.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _profile = widget.initialProfile;
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    try {
      final profileRes = await _supabase
          .from('profiles')
          .select('id, username, full_name, avatar_url, cover_url, bio, is_professional, is_verified')
          .eq('id', widget.userId)
          .maybeSingle();

      if (profileRes != null) {
        _profile = profileRes;
      }

      final followersRes = await _supabase
          .from('follows')
          .select('id')
          .eq('following_id', widget.userId);
      _followersCount = (followersRes as List).length;

      final followingRes = await _supabase
          .from('follows')
          .select('id')
          .eq('follower_id', widget.userId);
      _followingCount = (followingRes as List).length;

      final friendsRes = await _supabase
          .from('friend_requests')
          .select('id')
          .eq('status', 'accepted')
          .or('sender_id.eq.${widget.userId},receiver_id.eq.${widget.userId}');
      _friendsCount = (friendsRes as List).length;

      if (_myId.isNotEmpty && _myId != widget.userId) {
        final followCheck = await _supabase
            .from('follows')
            .select('id')
            .eq('follower_id', _myId)
            .eq('following_id', widget.userId)
            .maybeSingle();
        _isFollowing = followCheck != null;

        final reqCheck = await _supabase
            .from('friend_requests')
            .select('id, sender_id, receiver_id, status')
            .or('and(sender_id.eq.$_myId,receiver_id.eq.${widget.userId}),and(sender_id.eq.${widget.userId},receiver_id.eq.$_myId)')
            .maybeSingle();

        if (reqCheck == null) {
          _friendStatus = 'none';
          _requestId = null;
        } else {
          _requestId = reqCheck['id'].toString();
          if (reqCheck['status'] == 'accepted') {
            _friendStatus = 'accepted';
          } else if (reqCheck['sender_id'] == _myId) {
            _friendStatus = 'sent';
          } else {
            _friendStatus = 'received';
          }
        }
      }

      try {
        final postsRes = await _supabase
            .from('posts')
            .select()
            .eq('user_id', widget.userId)
            .order('created_at', ascending: false)
            .limit(30);
        _posts = List<Map<String, dynamic>>.from(postsRes);
      } catch (_) {
        _posts = [];
      }
    } catch (e) {
      debugPrint('Public profile load error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _safeDisplayName() {
    final full = (_profile?['full_name'] ?? '').toString().trim();
    if (full.isNotEmpty && !full.contains('@')) return full;
    final user = (_profile?['username'] ?? '').toString().trim();
    if (user.isNotEmpty && !user.contains('@')) return user;
    if (full.contains('@')) return full.split('@').first;
    return 'NB Tok User';
  }

  String _safeHandle() {
    final user = (_profile?['username'] ?? '').toString().trim();
    if (user.isNotEmpty && !user.contains('@')) {
      return user.startsWith('@') ? user : '@$user';
    }
    return '@${_safeDisplayName().toLowerCase().replaceAll(' ', '_')}';
  }
  Future<void> _toggleFollow() async {
    if (_actionBusy || _myId.isEmpty) return;
    setState(() => _actionBusy = true);
    try {
      if (_isFollowing) {
        await _supabase
            .from('follows')
            .delete()
            .eq('follower_id', _myId)
            .eq('following_id', widget.userId);
        setState(() {
          _isFollowing = false;
          if (_followersCount > 0) _followersCount--;
        });
      } else {
        await _supabase.from('follows').insert({
          'follower_id': _myId,
          'following_id': widget.userId,
        });
        setState(() {
          _isFollowing = true;
          _followersCount++;
        });
      }
    } catch (e) {
      debugPrint('Follow error: $e');
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _handleFriendAction(String action) async {
    if (_actionBusy || _myId.isEmpty) return;
    setState(() => _actionBusy = true);
    try {
      if (action == 'send') {
        final res = await _supabase
            .from('friend_requests')
            .insert({
              'sender_id': _myId,
              'receiver_id': widget.userId,
              'status': 'pending',
            })
            .select()
            .single();
        setState(() {
          _friendStatus = 'sent';
          _requestId = res['id'].toString();
        });
      } else if (action == 'accept' && _requestId != null) {
        await _supabase
            .from('friend_requests')
            .update({'status': 'accepted'})
            .eq('id', _requestId!);
        setState(() {
          _friendStatus = 'accepted';
          _friendsCount++;
        });
      } else if ((action == 'cancel' || action == 'delete' || action == 'unfriend') && _requestId != null) {
        final wasAccepted = _friendStatus == 'accepted';
        await _supabase.from('friend_requests').delete().eq('id', _requestId!);
        setState(() {
          _friendStatus = 'none';
          _requestId = null;
          if (wasAccepted && _friendsCount > 0) _friendsCount--;
        });
      }
    } catch (e) {
      debugPrint('Friend action error: $e');
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _safeDisplayName();
    final handle = _safeHandle();
    final bio = (_profile?['bio'] ?? '').toString().trim();
    final avatarUrl = (_profile?['avatar_url'] ?? '').toString().trim();
    final coverUrl = (_profile?['cover_url'] ?? '').toString().trim();
    final isPro = _profile?['is_professional'] == true;
    final isVerified = _profile?['is_verified'] == true;
    final isMe = _myId == widget.userId;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      body: _isLoading && _profile == null
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1877F2)))
          : RefreshIndicator(
              onRefresh: _loadAllData,
              child: ListView(
                children: [
                  Container(
                    color: Colors.white,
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
                                color: const Color(0xFFD8DADF),
                                image: coverUrl.isNotEmpty
                                    ? DecorationImage(image: NetworkImage(coverUrl), fit: BoxFit.cover)
                                    : null,
                              ),
                              child: coverUrl.isEmpty
                                  ? Container(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Color(0xFF1877F2), Color(0xFF42A5F5)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                            Positioned(
                              bottom: -48,
                              left: 16,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                child: CircleAvatar(
                                  radius: 48,
                                  backgroundColor: const Color(0xFF1877F2),
                                  backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                                  child: avatarUrl.isEmpty
                                      ? Text(
                                          name.isNotEmpty ? name[0].toUpperCase() : 'U',
                                          style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.bold),
                                        )
                                      : null,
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
                                      name,
                                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.black87),
                                    ),
                                  ),
                                  if (isVerified) ...[
                                    const SizedBox(width: 6),
                                    const Icon(Icons.verified, color: Color(0xFF1877F2), size: 20),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(handle, style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
                              if (isPro) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE7F3FF),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    'Digital Creator • Professional Mode',
                                    style: TextStyle(color: Color(0xFF1877F2), fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                              if (bio.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(bio, style: const TextStyle(fontSize: 14.5, color: Colors.black87)),
                              ],
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  _statPill('$_followersCount', 'Followers'),
                                  const SizedBox(width: 18),
                                  _statPill('$_followingCount', 'Following'),
                                  const SizedBox(width: 18),
                                  _statPill('$_friendsCount', 'Friends'),
                                ],
                              ),
                              if (!isMe) ...[
                                const SizedBox(height: 16),
                                _buildActionButtons(isPro),
                              ],
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Posts', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        if (_posts.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: Text('No public posts yet', style: TextStyle(color: Colors.grey.shade600)),
                            ),
                          )
                        else
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _posts.length,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 4,
                              mainAxisSpacing: 4,
                            ),
                            itemBuilder: (context, index) {
                              final post = _posts[index];
                              final media = (post['media_url'] ?? post['image_url'] ?? post['video_url'] ?? '').toString();
                              final caption = (post['caption'] ?? post['content'] ?? 'Post').toString();
                              return Container(
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(6),
                                  image: (media.isNotEmpty && !media.endsWith('.mp4'))
                                      ? DecorationImage(image: NetworkImage(media), fit: BoxFit.cover)
                                      : null,
                                ),
                                child: (media.isEmpty || media.endsWith('.mp4'))
                                    ? Center(
                                        child: Padding(
                                          padding: const EdgeInsets.all(6),
                                          child: Text(
                                            media.endsWith('.mp4') ? '▶ Video' : caption,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                                          ),
                                        ),
                                      )
                                    : null,
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _statPill(String count, String label) {
    return Row(
      children: [
        Text(count, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: Colors.grey.shade700, fontSize: 14)),
      ],
    );
  }

  Widget _buildActionButtons(bool isPro) {
    if (isPro) {
      return SizedBox(
        width: double.infinity,
        height: 42,
        child: ElevatedButton.icon(
          onPressed: _actionBusy ? null : _toggleFollow,
          style: ElevatedButton.styleFrom(
            backgroundColor: _isFollowing ? const Color(0xFFE4E6EB) : const Color(0xFF1877F2),
            foregroundColor: _isFollowing ? Colors.black87 : Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          icon: Icon(_isFollowing ? Icons.check : Icons.add, size: 19),
          label: Text(_isFollowing ? 'Following' : 'Follow', style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
      );
    }

    if (_friendStatus == 'received') {
      return Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 42,
              child: ElevatedButton(
                onPressed: _actionBusy ? null : () => _handleFriendAction('accept'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1877F2),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Confirm', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 42,
              child: ElevatedButton(
                onPressed: _actionBusy ? null : () => _handleFriendAction('delete'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE4E6EB),
                  foregroundColor: Colors.black87,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Delete', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        ],
      );
    }

    String label = 'Add Friend';
    IconData icon = Icons.person_add;
    Color bg = const Color(0xFF1877F2);
    Color fg = Colors.white;
    String action = 'send';

    if (_friendStatus == 'sent') {
      label = 'Cancel Request';
      icon = Icons.close;
      bg = const Color(0xFFE4E6EB);
      fg = Colors.black87;
      action = 'cancel';
    } else if (_friendStatus == 'accepted') {
      label = 'Friends';
      icon = Icons.people;
      bg = const Color(0xFFE4E6EB);
      fg = Colors.black87;
      action = 'unfriend';
    }

    return SizedBox(
      width: double.infinity,
      height: 42,
      child: ElevatedButton.icon(
        onPressed: _actionBusy ? null : () => _handleFriendAction(action),
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        icon: Icon(icon, size: 19),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }
}
