import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'public_profile_screen.dart';

class SocialSearchScreen extends StatefulWidget {
  const SocialSearchScreen({super.key});

  @override
  State<SocialSearchScreen> createState() => _SocialSearchScreenState();
}

class _SocialSearchScreenState extends State<SocialSearchScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _allUsers = [];
  List<Map<String, dynamic>> _incomingRequests = [];
  final Map<String, Map<String, dynamic>> _outgoingOrFriends = {};
  final Set<String> _followingIds = {};
  final Set<String> _busyUserIds = {};

  bool _isLoading = true;
  String _searchQuery = '';
  String _activeTab = 'suggestions';

  String get _myId => _supabase.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _loadSocialData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSocialData() async {
    setState(() => _isLoading = true);
    try {
      final usersRes = await _supabase
          .from('profiles')
          .select('id, username, full_name, avatar_url, bio, is_professional, is_verified')
          .neq('id', _myId)
          .order('full_name', ascending: true)
          .limit(100);

      final usersList = List<Map<String, dynamic>>.from(usersRes);
      final Map<String, Map<String, dynamic>> userById = {
        for (final u in usersList) u['id'].toString(): u
      };

      _outgoingOrFriends.clear();
      _incomingRequests = [];
      _followingIds.clear();

      if (_myId.isNotEmpty) {
        final reqRes = await _supabase
            .from('friend_requests')
            .select('id, sender_id, receiver_id, status')
            .or('sender_id.eq.$_myId,receiver_id.eq.$_myId');

        for (final row in (reqRes as List)) {
          final senderId = row['sender_id'].toString();
          final receiverId = row['receiver_id'].toString();
          final status = row['status'].toString();
          final otherId = senderId == _myId ? receiverId : senderId;

          if (status == 'pending' && receiverId == _myId) {
            final profile = userById[senderId];
            if (profile != null) {
              _incomingRequests.add({'request_id': row['id'].toString(), 'profile': profile});
            }
          } else {
            _outgoingOrFriends[otherId] = {
              'request_id': row['id'].toString(),
              'status': status,
              'is_sender': senderId == _myId,
            };
          }
        }

        final followRes = await _supabase
            .from('follows')
            .select('following_id')
            .eq('follower_id', _myId);
        for (final row in (followRes as List)) {
          _followingIds.add(row['following_id'].toString());
        }
      }

      if (mounted) setState(() => _allUsers = usersList);
    } catch (e) {
      debugPrint('Social load error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _cleanName(Map<String, dynamic> user) {
    final full = (user['full_name'] ?? '').toString().trim();
    if (full.isNotEmpty && !full.contains('@')) return full;
    final uname = (user['username'] ?? '').toString().trim();
    if (uname.isNotEmpty && !uname.contains('@')) return uname;
    if (full.contains('@')) return full.split('@').first;
    if (uname.contains('@')) return uname.split('@').first;
    return 'NB Tok User';
  }

  String _cleanSubtitle(Map<String, dynamic> user) {
    final bio = (user['bio'] ?? '').toString().trim();
    if (bio.isNotEmpty && !bio.contains('@')) return bio;
    if (user['is_professional'] == true) return 'Digital Creator';
    final uname = (user['username'] ?? '').toString().trim();
    if (uname.isNotEmpty && !uname.contains('@')) {
      return uname.startsWith('@') ? uname : '@$uname';
    }
    return 'Suggested for you';
  }

  void _openPublicProfile(Map<String, dynamic> user) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicProfileScreen(
          userId: user['id'].toString(),
          initialProfile: user,
        ),
      ),
    );
    _loadSocialData();
  }
  Future<void> _toggleFollow(String targetId) async {
    if (_busyUserIds.contains(targetId) || _myId.isEmpty) return;
    setState(() => _busyUserIds.add(targetId));
    try {
      if (_followingIds.contains(targetId)) {
        await _supabase
            .from('follows')
            .delete()
            .eq('follower_id', _myId)
            .eq('following_id', targetId);
        setState(() => _followingIds.remove(targetId));
      } else {
        await _supabase.from('follows').insert({
          'follower_id': _myId,
          'following_id': targetId,
        });
        setState(() => _followingIds.add(targetId));
      }
    } catch (e) {
      debugPrint('Follow error: $e');
    } finally {
      if (mounted) setState(() => _busyUserIds.remove(targetId));
    }
  }

  Future<void> _sendOrCancelFriend(String targetId) async {
    if (_busyUserIds.contains(targetId) || _myId.isEmpty) return;
    setState(() => _busyUserIds.add(targetId));
    try {
      final existing = _outgoingOrFriends[targetId];
      if (existing != null) {
        await _supabase.from('friend_requests').delete().eq('id', existing['request_id']);
        setState(() => _outgoingOrFriends.remove(targetId));
      } else {
        final res = await _supabase
            .from('friend_requests')
            .insert({
              'sender_id': _myId,
              'receiver_id': targetId,
              'status': 'pending',
            })
            .select()
            .single();
        setState(() {
          _outgoingOrFriends[targetId] = {
            'request_id': res['id'].toString(),
            'status': 'pending',
            'is_sender': true,
          };
        });
      }
    } catch (e) {
      debugPrint('Friend toggle error: $e');
    } finally {
      if (mounted) setState(() => _busyUserIds.remove(targetId));
    }
  }

  Future<void> _respondRequest(String requestId, Map<String, dynamic> profile, bool accept) async {
    final uid = profile['id'].toString();
    if (_busyUserIds.contains(uid)) return;
    setState(() => _busyUserIds.add(uid));
    try {
      if (accept) {
        await _supabase
            .from('friend_requests')
            .update({'status': 'accepted'})
            .eq('id', requestId);
        setState(() {
          _incomingRequests.removeWhere((e) => e['request_id'] == requestId);
          _outgoingOrFriends[uid] = {
            'request_id': requestId,
            'status': 'accepted',
            'is_sender': false,
          };
        });
      } else {
        await _supabase.from('friend_requests').delete().eq('id', requestId);
        setState(() {
          _incomingRequests.removeWhere((e) => e['request_id'] == requestId);
        });
      }
    } catch (e) {
      debugPrint('Respond request error: $e');
    } finally {
      if (mounted) setState(() => _busyUserIds.remove(uid));
    }
  }

  List<Map<String, dynamic>> _filteredUsers() {
    final q = _searchQuery.trim().toLowerCase();
    return _allUsers.where((u) {
      final uid = u['id'].toString();
      final isIncoming = _incomingRequests.any((r) => r['profile']['id'].toString() == uid);
      if (isIncoming && q.isEmpty) return false;

      if (_activeTab == 'friends') {
        final rel = _outgoingOrFriends[uid];
        final isFriend = rel != null && rel['status'] == 'accepted';
        final isFollowing = _followingIds.contains(uid);
        if (!isFriend && !isFollowing) return false;
      }

      if (q.isEmpty) return true;
      final name = _cleanName(u).toLowerCase();
      final sub = _cleanSubtitle(u).toLowerCase();
      return name.contains(q) || sub.contains(q);
    }).toList();
  }
  @override
  Widget build(BuildContext context) {
    final displayUsers = _filteredUsers();

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadSocialData,
          color: const Color(0xFF1877F2),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Friends',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.black87),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F2F5),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (val) => setState(() => _searchQuery = val),
                          decoration: InputDecoration(
                            hintText: 'Search people on NB Tok...',
                            hintStyle: TextStyle(color: Colors.grey.shade600, fontSize: 15),
                            prefixIcon: Icon(Icons.search, color: Colors.grey.shade600, size: 21),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _filterPill('Suggestions', 'suggestions'),
                          const SizedBox(width: 8),
                          _filterPill('Your Friends', 'friends'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (_isLoading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator(color: Color(0xFF1877F2))),
                )
              else ...[
                if (_incomingRequests.isNotEmpty && _activeTab == 'suggestions' && _searchQuery.isEmpty) ...[
                  SliverToBoxAdapter(
                    child: Container(
                      margin: const EdgeInsets.only(top: 8),
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                      child: Row(
                        children: [
                          const Text(
                            'Friend Requests',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_incomingRequests.length}',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFFE41E3F)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildIncomingRequestCard(_incomingRequests[index]),
                      childCount: _incomingRequests.length,
                    ),
                  ),
                ],
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.only(top: 8),
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Text(
                      _activeTab == 'friends' ? 'Friends & Following' : 'People You May Know',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                  ),
                ),
                if (displayUsers.isEmpty)
                  SliverToBoxAdapter(
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Text(
                          _activeTab == 'friends' ? 'No friends or following yet' : 'No people found',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 15),
                        ),
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildPersonTile(displayUsers[index]),
                      childCount: displayUsers.length,
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ],
          ),
        ),
      ),
    );
  }
  Widget _filterPill(String title, String key) {
    final selected = _activeTab == key;
    return GestureDetector(
      onTap: () => setState(() => _activeTab = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE7F3FF) : const Color(0xFFE4E6EB),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          title,
          style: TextStyle(
            color: selected ? const Color(0xFF1877F2) : Colors.black87,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildIncomingRequestCard(Map<String, dynamic> req) {
    final profile = Map<String, dynamic>.from(req['profile']);
    final reqId = req['request_id'].toString();
    final uid = profile['id'].toString();
    final name = _cleanName(profile);
    final avatar = (profile['avatar_url'] ?? '').toString().trim();
    final isVerified = profile['is_verified'] == true;
    final busy = _busyUserIds.contains(uid);

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _openPublicProfile(profile),
            child: CircleAvatar(
              radius: 36,
              backgroundColor: const Color(0xFF1877F2),
              backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
              child: avatar.isEmpty
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'U',
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => _openPublicProfile(profile),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                      ),
                      if (isVerified) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.verified, color: Color(0xFF1877F2), size: 16),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: ElevatedButton(
                          onPressed: busy ? null : () => _respondRequest(reqId, profile, true),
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: ElevatedButton(
                          onPressed: busy ? null : () => _respondRequest(reqId, profile, false),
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
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPersonTile(Map<String, dynamic> user) {
    final uid = user['id'].toString();
    final name = _cleanName(user);
    final subtitle = _cleanSubtitle(user);
    final avatar = (user['avatar_url'] ?? '').toString().trim();
    final isPro = user['is_professional'] == true;
    final isVerified = user['is_verified'] == true;
    final busy = _busyUserIds.contains(uid);

    final isFollowing = _followingIds.contains(uid);
    final rel = _outgoingOrFriends[uid];
    final relStatus = rel?['status']?.toString() ?? 'none';

    String btnText = 'Add Friend';
    Color btnBg = const Color(0xFF1877F2);
    Color btnFg = Colors.white;
    VoidCallback? onPressed = () => _sendOrCancelFriend(uid);

    if (isPro) {
      btnText = isFollowing ? 'Following' : 'Follow';
      btnBg = isFollowing ? const Color(0xFFE4E6EB) : const Color(0xFF1877F2);
      btnFg = isFollowing ? Colors.black87 : Colors.white;
      onPressed = () => _toggleFollow(uid);
    } else if (relStatus == 'pending') {
      btnText = 'Cancel';
      btnBg = const Color(0xFFE4E6EB);
      btnFg = Colors.black87;
    } else if (relStatus == 'accepted') {
      btnText = 'Friends';
      btnBg = const Color(0xFFE4E6EB);
      btnFg = Colors.black87;
    }

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _openPublicProfile(user),
            child: CircleAvatar(
              radius: 28,
              backgroundColor: const Color(0xFF1877F2),
              backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
              child: avatar.isEmpty
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'U',
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: () => _openPublicProfile(user),
              behavior: HitTestBehavior.opaque,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                      ),
                      if (isVerified) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.verified, color: Color(0xFF1877F2), size: 16),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 36,
            child: ElevatedButton(
              onPressed: busy ? null : onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: btnBg,
                foregroundColor: btnFg,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(btnText, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
            ),
          ),
        ],
      ),
    );
  }
}


class MessengerInboxScreen extends StatefulWidget {
  const MessengerInboxScreen({super.key});

  @override
  State<MessengerInboxScreen> createState() => _MessengerInboxScreenState();
}

class _MessengerInboxScreenState extends State<MessengerInboxScreen> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _contacts = [];
  bool _isLoading = true;

  String get _myEmail => _supabase.auth.currentUser?.email ?? '';

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    try {
      final res = await _supabase.from('profiles').select().limit(50);
      if (mounted) {
        setState(() {
          _contacts = List<Map<String, dynamic>>.from(res)
              .where((u) => u['email'] != _myEmail)
              .toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NB Tok Messenger')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _contacts.isEmpty
              ? const Center(child: Text('No users available to chat yet.'))
              : ListView.builder(
                  itemCount: _contacts.length,
                  itemBuilder: (context, index) {
                    final u = _contacts[index];
                    final email = (u['email'] ?? '').toString();
                    final name = (u['full_name'] ?? email).toString();
                    return ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFF1877F2),
                        child: Icon(Icons.chat, color: Colors.white),
                      ),
                      title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: const Text('Tap to send a message'),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DirectChatScreen(peerEmail: email, peerName: name),
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}
class DirectChatScreen extends StatefulWidget {
  final String peerEmail;
  final String peerName;
  const DirectChatScreen({super.key, required this.peerEmail, required this.peerName});

  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends State<DirectChatScreen> {
  final _supabase = Supabase.instance.client;
  final _msgController = TextEditingController();
  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;

  String get _myEmail => _supabase.auth.currentUser?.email ?? '';

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  Future<void> _loadMessages() async {
    try {
      final res = await _supabase
          .from('messages')
          .select()
          .or('and(sender_email.eq.$_myEmail,receiver_email.eq.${widget.peerEmail}),and(sender_email.eq.${widget.peerEmail},receiver_email.eq.$_myEmail)')
          .order('created_at', ascending: true);
      if (mounted) {
        setState(() {
          _messages = List<Map<String, dynamic>>.from(res);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || _myEmail.isEmpty) return;
    _msgController.clear();
    await _supabase.from('messages').insert({
      'sender_email': _myEmail,
      'receiver_email': widget.peerEmail,
      'text': text,
    });
    _loadMessages();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.peerName),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadMessages),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? const Center(child: Text('Say hello! Start your conversation.'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final m = _messages[index];
                          final isMe = m['sender_email'] == _myEmail;
                          return Align(
                            alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: isMe ? const Color(0xFF1877F2) : Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Text(
                                (m['text'] ?? '').toString(),
                                style: TextStyle(color: isMe ? Colors.white : Colors.black87, fontSize: 15),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      decoration: InputDecoration(
                        hintText: 'Write a message...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: const Color(0xFF1877F2),
                    child: IconButton(
                      icon: const Icon(Icons.send, color: Colors.white),
                      onPressed: _sendMessage,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AlertsNotificationsTab extends StatefulWidget {
  const AlertsNotificationsTab({super.key});

  @override
  State<AlertsNotificationsTab> createState() => _AlertsNotificationsTabState();
}

class _AlertsNotificationsTabState extends State<AlertsNotificationsTab> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;

  String get _myEmail => _supabase.auth.currentUser?.email ?? '';

  @override
  void initState() {
    super.initState();
    _loadAlerts();
  }

  Future<void> _loadAlerts() async {
    if (_myEmail.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      final res = await _supabase
          .from('friendships')
          .select()
          .eq('receiver_email', _myEmail)
          .eq('status', 'pending')
          .order('created_at', ascending: false);
      if (mounted) {
        setState(() {
          _requests = List<Map<String, dynamic>>.from(res);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _respondRequest(String id, bool accept) async {
    if (accept) {
      await _supabase.from('friendships').update({'status': 'accepted'}).eq('id', id);
    } else {
      await _supabase.from('friendships').delete().eq('id', id);
    }
    _loadAlerts();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(accept ? 'Friend request accepted!' : 'Request deleted.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _loadAlerts,
      child: _requests.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 120),
                Center(child: Text('No new notifications or friend requests.')),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _requests.length,
              itemBuilder: (context, index) {
                final req = _requests[index];
                final sender = (req['sender_email'] ?? '').toString();
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFF1877F2),
                      child: Icon(Icons.person_add, color: Colors.white),
                    ),
                    title: Text('$sender sent you a friend request'),
                    subtitle: Row(
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1877F2),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _respondRequest(req['id'].toString(), true),
                          child: const Text('Confirm'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => _respondRequest(req['id'].toString(), false),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
