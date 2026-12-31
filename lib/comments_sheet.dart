import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'public_profile_screen.dart';
import 'diamond_gift_sheet.dart';

class CommentsSheet extends StatefulWidget {
  final String postId;
  final String postOwnerId;
  final VoidCallback? onCommentAdded;

  const CommentsSheet({
    super.key,
    required this.postId,
    required this.postOwnerId,
    this.onCommentAdded,
  });

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  List<Map<String, dynamic>> _comments = [];
  Map<String, Map<String, dynamic>> _profiles = {};
  Map<String, String> _myReactions = {};
  Set<String> _followingIds = {};
  Set<String> _friendOrRequestedIds = {};
  final Set<String> _busyRelationIds = {};

  bool _isLoading = true;
  bool _isSending = false;
  String? _replyToId;
  String? _replyToName;

  String get _myId => _supabase.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _loadCommentsAndRelations();
  }

  @override
  void dispose() {
    _commentController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadCommentsAndRelations() async {
    setState(() => _isLoading = true);
    try {
      final res = await _supabase
          .from('post_comments')
          .select()
          .eq('post_id', widget.postId)
          .order('created_at', ascending: true);

      final list = List<Map<String, dynamic>>.from(res);
      final userIds = list.map((e) => e['user_id'].toString()).toSet().toList();

      if (userIds.isNotEmpty) {
        final profRes = await _supabase
            .from('profiles') 

            .select('id, username, full_name, avatar_url, bio, is_professional, is_verified  diamonds')
            .inFilter('id', userIds);

        _profiles = {
          for (final p in (profRes as List)) p['id'].toString(): Map<String, dynamic>.from(p)
        };
      }

      if (_myId.isNotEmpty) {
        final commentIds = list.map((e) => e['id'].toString()).toList();
        if (commentIds.isNotEmpty) {
          final reactRes = await _supabase
              .from('comment_reactions')
              .select('comment_id, reaction')
              .eq('user_id', _myId)
              .inFilter('comment_id', commentIds);
          _myReactions = {
            for (final r in (reactRes as List))
              r['comment_id'].toString(): r['reaction'].toString()
          };
        }

        final followRes = await _supabase
            .from('follows')
            .select('following_id')
            .eq('follower_id', _myId);
        _followingIds = (followRes as List).map((e) => e['following_id'].toString()).toSet();

        final reqRes = await _supabase
            .from('friend_requests')
            .select('sender_id, receiver_id')
            .or('sender_id.eq.$_myId,receiver_id.eq.$_myId');
        _friendOrRequestedIds = (reqRes as List).map((r) {
          final s = r['sender_id'].toString();
          final rec = r['receiver_id'].toString();
          return s == _myId ? rec : s;
        }).toSet();
      }

      if (mounted) {
        setState(() => _comments = list);
      }
    } catch (e) {
      debugPrint('Comments load error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _cleanName(Map<String, dynamic>? user) {
    if (user == null) return 'NB Tok User';
    final full = (user['full_name'] ?? '').toString().trim();
    if (full.isNotEmpty && !full.contains('@')) return full;
    final uname = (user['username'] ?? '').toString().trim();
    if (uname.isNotEmpty && !uname.contains('@')) return uname;
    if (full.contains('@')) return full.split('@').first;
    return 'NB Tok User';
  }

  String _formatRelativeTime(dynamic rawDate) {
    if (rawDate == null) return 'Just now';
    final dt = DateTime.tryParse(rawDate.toString())?.toLocal();
    if (dt == null) return 'Just now';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d';
    if (diff.inDays < 30) return '${(diff.inDays / 7).floor()}w';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()}mo';
    return '${(diff.inDays / 365).floor()}y';
  }

  void _openProfile(String userId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicProfileScreen(
          userId: userId,
          initialProfile: _profiles[userId],
        ),
      ),
    );
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _myId.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      final inserted = await _supabase
          .from('post_comments')
          .insert({
            'post_id': widget.postId,
            'user_id': _myId,
            'parent_id': _replyToId,
            'content': text,
          })
          .select()
          .single();

      if (!_profiles.containsKey(_myId)) {
        final me = await _supabase
            .from('profiles')
            .select('id, username, full_name, avatar_url, bio, is_professional, is_verified')
            .eq('id', _myId)
            .maybeSingle();
        if (me != null) {
          _profiles[_myId] = Map<String, dynamic>.from(me);
        }
      }

      setState(() {
        _comments.add(Map<String, dynamic>.from(inserted));
        _commentController.clear();
        _replyToId = null;
        _replyToName = null;
      });
      widget.onCommentAdded?.call();
    } catch (e) {
      debugPrint('Submit comment error: $e');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }
  Future<void> _toggleReaction(Map<String, dynamic> comment, String type) async {
    if (_myId.isEmpty) return;
    final cid = comment['id'].toString();
    final current = _myReactions[cid];
    int likes = (comment['likes_count'] ?? 0) as int;
    int dislikes = (comment['dislikes_count'] ?? 0) as int;

    setState(() {
      if (current == type) {
        _myReactions.remove(cid);
        if (type == 'like' && likes > 0) likes--;
        if (type == 'dislike' && dislikes > 0) dislikes--;
      } else {
        if (current == 'like' && likes > 0) likes--;
        if (current == 'dislike' && dislikes > 0) dislikes--;
        _myReactions[cid] = type;
        if (type == 'like') likes++;
        if (type == 'dislike') dislikes++;
      }
      comment['likes_count'] = likes;
      comment['dislikes_count'] = dislikes;
    });

    try {
      if (current == type) {
        await _supabase
            .from('comment_reactions')
            .delete()
            .eq('comment_id', cid)
            .eq('user_id', _myId);
      } else {
        await _supabase.from('comment_reactions').upsert({
          'comment_id': cid,
          'user_id': _myId,
          'reaction': type,
        }, onConflict: 'comment_id,user_id');
      }

      await _supabase.from('post_comments').update({
        'likes_count': likes,
        'dislikes_count': dislikes,
      }).eq('id', cid);
    } catch (e) {
      debugPrint('Reaction error: $e');
    }
  }

  Future<void> _quickConnect(String targetId, bool isPro) async {
    if (_myId.isEmpty || _busyRelationIds.contains(targetId)) return;
    setState(() => _busyRelationIds.add(targetId));
    try {
      if (isPro) {
        await _supabase.from('follows').insert({
          'follower_id': _myId,
          'following_id': targetId,
        });
        setState(() => _followingIds.add(targetId));
      } else {
        await _supabase.from('friend_requests').insert({
          'sender_id': _myId,
          'receiver_id': targetId,
          'status': 'pending',
        });
        setState(() => _friendOrRequestedIds.add(targetId));
      }
    } catch (e) {
      debugPrint('Quick connect error: $e');
    } finally {
      if (mounted) setState(() => _busyRelationIds.remove(targetId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final topLevel = _comments.where((c) => c['parent_id'] == null).toList();
    final Map<String, List<Map<String, dynamic>>> repliesMap = {};
    for (final c in _comments) {
      final pid = c['parent_id']?.toString();
      if (pid != null && pid.isNotEmpty) {
        repliesMap.putIfAbsent(pid, () => []).add(c);
      }
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.78,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Comments (${_comments.length})',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.black87),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.black54),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF1877F2)))
                  : topLevel.isEmpty
                      ? Center(
                          child: Text(
                            'No comments yet. Be the first to comment!',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 14.5),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          itemCount: topLevel.length,
                          itemBuilder: (context, index) {
                            final comment = topLevel[index];
                            final cid = comment['id'].toString();
                            final replies = repliesMap[cid] ?? [];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildCommentTile(comment, isReply: false),
                                if (replies.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 42),
                                    child: Column(
                                      children: replies
                                          .map((r) => _buildCommentTile(r, isReply: true))
                                          .toList(),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
            ),
            if (_replyToName != null)
              Container(
                color: const Color(0xFFE7F3FF),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Text(
                      'Replying to $_replyToName',
                      style: const TextStyle(color: Color(0xFF1877F2), fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => setState(() {
                        _replyToId = null;
                        _replyToName = null;
                      }),
                      child: const Icon(Icons.close, size: 18, color: Color(0xFF1877F2)),
                    ),
                  ],
                ),
              ),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F2F5),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: TextField(
                          controller: _commentController,
                          focusNode: _focusNode,
                          minLines: 1,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            hintText: 'Write a comment...',
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _isSending ? null : _submitComment,
                      icon: Icon(
                        Icons.send_rounded,
                        color: _isSending ? Colors.grey : const Color(0xFF1877F2),
                        size: 26,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildCommentTile(Map<String, dynamic> comment, {required bool isReply}) {
    final cid = comment['id'].toString();
    final uid = comment['user_id'].toString();
    final profile = _profiles[uid];
    final name = _cleanName(profile);
    final avatar = (profile?['avatar_url'] ?? '').toString().trim();
    final isPro = profile?['is_professional'] == true;
    final isVerified = profile?['is_verified'] == true;
    final content = (comment['content'] ?? '').toString();
    final timeText = _formatRelativeTime(comment['created_at']);

    final likes = (comment['likes_count'] ?? 0) as int;
    final dislikes = (comment['dislikes_count'] ?? 0) as int;
    final myReact = _myReactions[cid];

    final isMe = uid == _myId;
    final isAuthor = uid == widget.postOwnerId;
    final alreadyConnected = _followingIds.contains(uid) || _friendOrRequestedIds.contains(uid);
    final showConnectBtn = !isMe && !alreadyConnected && _myId.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => _openProfile(uid),
            child: CircleAvatar(
              radius: isReply ? 15 : 18,
              backgroundColor: const Color(0xFF1877F2),
              backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
              child: avatar.isEmpty
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'U',
                      style: TextStyle(color: Colors.white, fontSize: isReply ? 12 : 14, fontWeight: FontWeight.bold),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F2F5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          GestureDetector(
                            onTap: () => _openProfile(uid),
                            child: Text(
                              name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Colors.black87),
                            ),
                          ),
                          if (isVerified) ...[
                            const SizedBox(width: 3),
                            const Icon(Icons.verified, color: Color(0xFF1877F2), size: 14),
                          ],
                          if (isAuthor) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade300,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('Author', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600)),
                            ),
                          ] else if (showConnectBtn) ...[
                            const Text(' • ', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                            GestureDetector(
                              onTap: () => _quickConnect(uid, isPro),
                              child: Text(
                                isPro ? 'Follow' : 'Add Friend',
                                style: const TextStyle(
                                  color: Color(0xFF1877F2),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(content, style: const TextStyle(fontSize: 14, color: Colors.black87)),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(timeText, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                    const SizedBox(width: 14),
                    GestureDetector(
                      onTap: () => _toggleReaction(comment, 'like'),
                      child: Row(
                        children: [
                          Icon(
                            myReact == 'like' ? Icons.thumb_up : Icons.thumb_up_outlined,
                            size: 14,
                            color: myReact == 'like' ? const Color(0xFF1877F2) : Colors.grey.shade600,
                          ),
                          if (likes > 0) ...[
                            const SizedBox(width: 3),
                            Text(
                              '$likes',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: myReact == 'like' ? const Color(0xFF1877F2) : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    GestureDetector(
                      onTap: () => _toggleReaction(comment, 'dislike'),
                      child: Row(
                        children: [
                          Icon(
                            myReact == 'dislike' ? Icons.thumb_down : Icons.thumb_down_outlined,
                            size: 14,
                            color: myReact == 'dislike' ? Colors.redAccent : Colors.grey.shade600,
                          ),
                          if (dislikes > 0) ...[
                            const SizedBox(width: 3),
                            Text(
                              '$dislikes',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: myReact == 'dislike' ? Colors.redAccent : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _replyToId = comment['parent_id']?.toString() ?? cid;
                          _replyToName = name;
                        });
                        _focusNode.requestFocus();
                      },
                      child: Text(
                        'Reply',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
