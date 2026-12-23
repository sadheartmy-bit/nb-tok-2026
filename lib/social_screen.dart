import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SocialSearchScreen extends StatefulWidget {
  const SocialSearchScreen({super.key});

  @override
  State<SocialSearchScreen> createState() => _SocialSearchScreenState();
}

class _SocialSearchScreenState extends State<SocialSearchScreen> {
  final _supabase = Supabase.instance.client;
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _users = [];
  final Set<String> _sentRequests = {};
  bool _isLoading = true;

  String get _myEmail => _supabase.auth.currentUser?.email ?? '';

  @override
  void initState() {
    super.initState();
    _searchUsers('');
  }

  Future<void> _searchUsers(String query) async {
    setState(() => _isLoading = true);
    try {
      final res = query.trim().isEmpty
          ? await _supabase.from('profiles').select().limit(30)
          : await _supabase
              .from('profiles')
              .select()
              .or('full_name.ilike.%$query%,email.ilike.%$query%')
              .limit(30);

      if (_myEmail.isNotEmpty) {
        final reqs = await _supabase
            .from('friendships')
            .select('receiver_email')
            .eq('sender_email', _myEmail);
        _sentRequests
          ..clear()
          ..addAll((reqs as List).map((e) => e['receiver_email'].toString()));
      }

      if (mounted) {
        setState(() {
          _users = List<Map<String, dynamic>>.from(res)
              .where((u) => u['email'] != _myEmail)
              .toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendFriendRequest(String targetEmail) async {
    if (_myEmail.isEmpty) return;
    setState(() => _sentRequests.add(targetEmail));
    await _supabase.from('friendships').insert({
      'sender_email': _myEmail,
      'receiver_email': targetEmail,
      'status': 'pending',
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Friend request sent to $targetEmail!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: true,
          onChanged: _searchUsers,
          decoration: const InputDecoration(
            hintText: 'Search people on NB Tok...',
            border: InputBorder.none,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _users.isEmpty
              ? const Center(child: Text('No users found.'))
              : ListView.builder(
                  itemCount: _users.length,
                  itemBuilder: (context, index) {
                    final u = _users[index];
                    final email = (u['email'] ?? '').toString();
                    final name = (u['full_name'] ?? email).toString();
                    final isSent = _sentRequests.contains(email);

                    return ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFF1877F2),
                        child: Icon(Icons.person, color: Colors.white),
                      ),
                      title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(email),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isSent ? Colors.grey : const Color(0xFF1877F2),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: isSent ? null : () => _sendFriendRequest(email),
                        child: Text(isSent ? 'Requested' : 'Add Friend'),
                      ),
                    );
                  },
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
