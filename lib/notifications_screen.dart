import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'public_profile_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;
  String _selectedFilter = 'all';

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    final myId = _supabase.auth.currentUser?.id;
    if (myId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final res = await _supabase
          .from('notifications')
          .select()
          .eq('user_id', myId)
          .order('created_at', ascending: false)
          .limit(60);

      if (mounted) {
        setState(() {
          _notifications = List<Map<String, dynamic>>.from(res);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsRead(String notifId) async {
    try {
      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('id', notifId);
      setState(() {
        final idx = _notifications.indexWhere((n) => n['id'].toString() == notifId);
        if (idx != -1) _notifications[idx]['is_read'] = true;
      });
    } catch (_) {}
  }

  Future<void> _markAllAsRead() async {
    final myId = _supabase.auth.currentUser?.id;
    if (myId == null) return;
    try {
      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', myId)
          .eq('is_read', false);
      setState(() {
        for (final n in _notifications) {
          n['is_read'] = true;
        }
      });
    } catch (_) {}
  }

  List<Map<String, dynamic>> get _filteredNotifications {
    if (_selectedFilter == 'all') return _notifications;
    return _notifications.where((n) {
      final type = (n['type'] ?? '').toString().toLowerCase();
      if (_selectedFilter == 'social') {
        return type == 'like' || type == 'comment' || type == 'mention';
      }
      if (_selectedFilter == 'requests') {
        return type == 'follow' || type == 'friend_request' || type == 'friend_accept';
      }
      if (_selectedFilter == 'earnings') {
        return type == 'gift' || type == 'earning' || type == 'live';
      }
      return true;
    }).toList();
  }

  String _timeAgo(String? iso) {
    if (iso == null || iso.isEmpty) return 'Just now';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Just now';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${(diff.inDays / 7).floor()}w ago';
  }

  IconData _getTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'like':
        return Icons.favorite;
      case 'comment':
        return Icons.chat_bubble;
      case 'follow':
      case 'friend_request':
      case 'friend_accept':
        return Icons.person_add;
      case 'gift':
      case 'earning':
        return Icons.monetization_on;
      case 'live':
        return Icons.videocam;
      default:
        return Icons.notifications;
    }
  }

  Color _getTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'like':
        return Colors.redAccent;
      case 'comment':
        return const Color(0xFF1877F2);
      case 'follow':
      case 'friend_request':
      case 'friend_accept':
        return Colors.teal;
      case 'gift':
      case 'earning':
        return Colors.amber.shade700;
      case 'live':
        return Colors.deepPurple;
      default:
        return Colors.blueGrey;
    }
  }

    void _onNotificationTap(Map<String, dynamic> item) {
    final id = item['id'].toString();
    if (item['is_read'] != true) {
      _markAsRead(id);
    }

    final type = (item['type'] ?? '').toString().toLowerCase();
    final actorId = (item['actor_id'] ?? item['sender_id'] ?? '').toString();
    final title = (item['title'] ?? 'Notification').toString();
    final body = (item['body'] ?? item['message'] ?? '').toString();

    if ((type == 'follow' ||
            type == 'friend_request' ||
            type == 'friend_accept' ||
            type == 'like' ||
            type == 'comment') &&
        actorId.isNotEmpty) {
            Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PublicProfileScreen(userId: actorId),
        ),
      );

      return;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            if (body.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(body, style: const TextStyle(fontSize: 15, height: 1.4)),
            ],
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  
  @override
  Widget build(BuildContext context) {
    final items = _filteredNotifications;
    final unreadCount = _notifications.where((n) => n['is_read'] != true).length;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        foregroundColor: Colors.black,
        title: Row(
          children: [
            const Text(
              'Notifications',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            if (unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFE41E3F),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$unreadCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: _markAllAsRead,
              child: const Text(
                'Mark all read',
                style: TextStyle(
                  color: Color(0xFF1877F2),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: [
                _buildFilterChip('All', 'all'),
                _buildFilterChip('Likes & Comments', 'social'),
                _buildFilterChip('Follows & Friends', 'requests'),
                _buildFilterChip('Gifts & Live', 'earnings'),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadNotifications,
                    child: items.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 120),
                              Icon(Icons.notifications_none, size: 56, color: Colors.black26),
                              SizedBox(height: 12),
                              Center(
                                child: Text(
                                  'No notifications yet',
                                  style: TextStyle(color: Colors.black54, fontSize: 15),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            itemCount: items.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final item = items[index];
                              final isUnread = item['is_read'] != true;
                              final type = (item['type'] ?? 'general').toString();
                              final title = (item['title'] ?? 'NB Tok Activity').toString();
                              final body = (item['body'] ?? item['message'] ?? '').toString();
                              final avatarUrl = (item['actor_avatar'] ?? '').toString();
                              final timeText = _timeAgo(item['created_at']?.toString());

                              return InkWell(
                                onTap: () => _onNotificationTap(item),
                                child: Container(
                                  color: isUnread ? const Color(0xFFE7F3FF) : Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          CircleAvatar(
                                            radius: 26,
                                            backgroundColor: const Color(0xFFE4E6EB),
                                            backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                                            child: avatarUrl.isEmpty
                                                ? const Icon(Icons.person, color: Colors.black54, size: 28)
                                                : null,
                                          ),
                                          Positioned(
                                            bottom: -2,
                                            right: -2,
                                            child: CircleAvatar(
                                              radius: 11.5,
                                              backgroundColor: Colors.white,
                                              child: CircleAvatar(
                                                radius: 10,
                                                backgroundColor: _getTypeColor(type),
                                                child: Icon(_getTypeIcon(type), size: 12, color: Colors.white),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            RichText(
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              text: TextSpan(
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  height: 1.3,
                                                  color: isUnread ? const Color(0xFF050505) : const Color(0xFF1C1E21),
                                                  fontWeight: isUnread ? FontWeight.w700 : FontWeight.w400,
                                                ),
                                                children: [
                                                  TextSpan(text: title),
                                                  if (body.isNotEmpty)
                                                    TextSpan(
                                                      text: ' $body',
                                                      style: TextStyle(
                                                        fontWeight: isUnread ? FontWeight.w600 : FontWeight.w400,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              timeText,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: isUnread ? const Color(0xFF1877F2) : const Color(0xFF65676B),
                                                fontWeight: isUnread ? FontWeight.w700 : FontWeight.w400,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isUnread)
                                        Container(
                                          margin: const EdgeInsets.only(left: 8),
                                          width: 11,
                                          height: 11,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF1877F2),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final selected = _selectedFilter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: const Color(0xFF1877F2),
        backgroundColor: const Color(0xFFF0F2F5),
        labelStyle: TextStyle(
          color: selected ? Colors.white : Colors.black87,
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
        ),
        onSelected: (_) => setState(() => _selectedFilter = value),
      ),
    );
  }
}
