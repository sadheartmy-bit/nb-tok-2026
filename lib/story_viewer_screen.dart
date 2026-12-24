import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:video_player/video_player.dart';

class StoryViewerScreen extends StatefulWidget {
  final List<Map<String, dynamic>> stories;
  final int initialIndex;
  final VoidCallback? onStoryViewed;

  const StoryViewerScreen({
    super.key,
    required this.stories,
    this.initialIndex = 0,
    this.onStoryViewed,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen>
    with SingleTickerProviderStateMixin {
  static const Color fbWhite = Color(0xFFFFFFFF);
  static const Color fbBlue = Color(0xFF1877F2);
  static const Color fbText = Color(0xFF050505);
  static const Color fbBg = Color(0xFFF0F2F5);

  final _supabase = Supabase.instance.client;
  final _audioPlayer = AudioPlayer();
  final _commentController = TextEditingController();

  late int _currentIndex;
  late AnimationController _progressController;
  VideoPlayerController? _videoController;

  int _viewsCount = 0;
  int _commentsCount = 0;
  final List<String> _floatingEmojis = [];

  final List<List<Color>> _storyGradients = [
    [const Color(0xFF1877F2), const Color(0xFF00C6FF)],
    [const Color(0xFFFF416C), const Color(0xFFFF4B2B)],
    [const Color(0xFF8E2DE2), const Color(0xFF4A00E0)],
    [const Color(0xFF11998E), const Color(0xFF38EF7D)],
    [const Color(0xFFF7971E), const Color(0xFFFFD200)],
  ];

  final List<String> _quickReactions = [
    '👍', '❤️', '😂', '😮', '😢', '😡', '🔥', '👏', '😍', '🙏', '💯', '🎉'
  ];

  final List<String> _allEmojis = [
    '❤️', '👍', '😂', '😮', '😢', '😡', '🔥', '👏', '😍', '🙏', '💯', '🎉',
    '🥰', '😘', '🤩', '🥳', '😎', '🤗', '🤭', '🤫', '🤔', '🫡', '🥹', '😭',
    '💔', '💖', '💗', '💓', '💞', '💕', '💘', '💝', '✨', '🌟', '💫', '🌈',
    '🌹', '🌺', '🌸', '🌻', '🍀', '🇳🇵', '🌍', '👑', '💎', '🎵', '🎶', '🏆',
    '🥇', '💪', '🙌', '🫶', '🤝', '✌️', '🤟', '🤘', '👌', '🤌', '🦋', '🕊️',
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) _nextStory();
      });
    _loadCurrentStory();
  }

  @override
  void dispose() {
    _progressController.dispose();
    _videoController?.dispose();
    _audioPlayer.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentStory() async {
    _progressController.stop();
    _progressController.reset();
    await _audioPlayer.stop();
    await _videoController?.dispose();
    _videoController = null;

    if (!mounted || widget.stories.isEmpty) return;
    final story = widget.stories[_currentIndex];
    final storyId = story['id'].toString();
    final mediaType = (story['media_type'] ?? 'image').toString();
    final mediaUrl = (story['media_url'] ?? '').toString();
    final musicUrl = (story['music_url'] ?? '').toString();

    await _recordView(storyId);
    await _fetchCounts(storyId);

    if (musicUrl.isNotEmpty) {
      try {
        await _audioPlayer.play(UrlSource(musicUrl));
      } catch (_) {}
    }

    if (mediaType == 'video' && mediaUrl.isNotEmpty) {
      _videoController = VideoPlayerController.networkUrl(Uri.parse(mediaUrl));
      await _videoController!.initialize();
      final d = _videoController!.value.duration;
      _progressController.duration =
          d.inSeconds > 0 ? d : const Duration(seconds: 10);
      await _videoController!.play();
    } else {
      _progressController.duration = const Duration(seconds: 8);
    }
    if (mounted) setState(() {});
    _progressController.forward();
  }

  Future<void> _recordView(String storyId) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;
      await _supabase.from('story_views').upsert({
        'story_id': storyId,
        'viewer_id': user.id,
        'viewed_at': DateTime.now().toIso8601String(),
      }, onConflict: 'story_id,viewer_id');
      widget.onStoryViewed?.call();
    } catch (_) {}
  }

  Future<void> _fetchCounts(String storyId) async {
    try {
      final v = await _supabase
          .from('story_views')
          .select('id')
          .eq('story_id', storyId);
      final c = await _supabase
          .from('story_comments')
          .select('id')
          .eq('story_id', storyId);
      if (mounted) {
        setState(() {
          _viewsCount = (v as List).length;
          _commentsCount = (c as List).length;
        });
      }
    } catch (_) {}
  }

  void _nextStory() {
    if (_currentIndex < widget.stories.length - 1) {
      setState(() => _currentIndex++);
      _loadCurrentStory();
    } else {
      Navigator.pop(context);
    }
  }

  void _prevStory() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
      _loadCurrentStory();
    } else {
      _progressController.forward(from: 0);
    }
  }

  Future<void> _sendReaction(String emoji) async {
    setState(() => _floatingEmojis.add(emoji));
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted && _floatingEmojis.isNotEmpty) {
        setState(() => _floatingEmojis.removeAt(0));
      }
    });
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;
      await _supabase.from('story_likes').insert({
        'story_id': widget.stories[_currentIndex]['id'].toString(),
        'user_id': user.id,
        'reaction': emoji,
        'created_at': DateTime.now().toIso8601String(),
      });
    } catch (_) {}
  }

  void _openAllEmojis() {
    _progressController.stop();
    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(14),
        child: GridView.builder(
          shrinkWrap: true,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 6,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
          ),
          itemCount: _allEmojis.length,
          itemBuilder: (_, i) => GestureDetector(
            onTap: () {
              Navigator.pop(ctx);
              _sendReaction(_allEmojis[i]);
            },
            child: Center(
              child: Text(_allEmojis[i], style: const TextStyle(fontSize: 30)),
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      if (mounted) _progressController.forward();
    });
  }

  void _openViewers() async {
    _progressController.stop();
    final storyId = widget.stories[_currentIndex]['id'].toString();
    final viewsData = await _supabase
        .from('story_views')
        .select('viewer_id, viewed_at, profiles(username, full_name, avatar_url)')
        .eq('story_id', storyId)
        .order('viewed_at', ascending: false);
    final rxData = await _supabase
        .from('story_likes')
        .select('user_id, reaction')
        .eq('story_id', storyId);

    final Map<String, List<String>> rxMap = {};
    for (final r in (rxData as List)) {
      rxMap
          .putIfAbsent(r['user_id'].toString(), () => [])
          .add(r['reaction'].toString());
    }
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        final viewers = viewsData as List;
        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.55,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.visibility, color: fbBlue),
                    const SizedBox(width: 8),
                    Text(
                      'Viewers (${viewers.length})',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: fbText,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: viewers.isEmpty
                    ? const Center(child: Text('No views yet'))
                    : ListView.builder(
                        itemCount: viewers.length,
                        itemBuilder: (_, i) {
                          final item = viewers[i];
                          final p = item['profiles'] ?? {};
                          final uid = item['viewer_id'].toString();
                          final avatar = (p['avatar_url'] ?? '').toString();
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundImage: avatar.isNotEmpty
                                  ? NetworkImage(avatar)
                                  : null,
                              child: avatar.isEmpty
                                  ? const Icon(Icons.person)
                                  : null,
                            ),
                            title: Text(
                              (p['full_name'] ?? p['username'] ?? 'User')
                                  .toString(),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              timeago.format(
                                DateTime.parse(item['viewed_at'].toString()),
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Text(
                              (rxMap[uid] ?? []).take(6).join(' '),
                              style: const TextStyle(fontSize: 18),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      if (mounted) _progressController.forward();
    });
  }

  void _openComments() {
    _progressController.stop();
    final storyId = widget.stories[_currentIndex]['id'].toString();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModal) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.58,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'Story Comments',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: fbText,
                    ),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: FutureBuilder(
                    future: _supabase
                        .from('story_comments')
                        .select(
                          'id, comment_text, created_at, profiles(username, full_name)',
                        )
                        .eq('story_id', storyId)
                        .order('created_at', ascending: true),
                    builder: (_, snap) {
                      if (!snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final comments = snap.data as List;
                      if (comments.isEmpty) {
                        return const Center(child: Text('No comments yet'));
                      }
                      return ListView.builder(
                        itemCount: comments.length,
                        itemBuilder: (_, i) {
                          final c = comments[i];
                          final p = c['profiles'] ?? {};
                          return ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: fbBg,
                              child: Icon(Icons.person, color: fbText),
                            ),
                            title: Text(
                              (p['full_name'] ?? p['username'] ?? 'User')
                                  .toString(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(c['comment_text'].toString()),
                          );
                        },
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          decoration: InputDecoration(
                            hintText: 'Write a comment...',
                            filled: true,
                            fillColor: fbBg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CircleAvatar(
                        backgroundColor: fbBlue,
                        child: IconButton(
                          icon: const Icon(
                            Icons.send,
                            color: fbWhite,
                            size: 18,
                          ),
                          onPressed: () async {
                            final txt = _commentController.text.trim();
                            final user = _supabase.auth.currentUser;
                            if (txt.isEmpty || user == null) return;
                            _commentController.clear();
                            await _supabase.from('story_comments').insert({
                              'story_id': storyId,
                              'user_id': user.id,
                              'comment_text': txt,
                              'created_at': DateTime.now().toIso8601String(),
                            });
                            setModal(() {});
                            _fetchCounts(storyId);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      if (mounted) _progressController.forward();
    });
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.stories[_currentIndex];
    final mediaType = (story['media_type'] ?? 'image').toString();
    final mediaUrl = (story['media_url'] ?? '').toString();
    final caption = (story['caption'] ?? '').toString();
    final author = (story['author_name'] ?? 'NB Tok User').toString();
    final musicTitle = (story['music_title'] ?? '').toString();
    final sticker = (story['sticker'] ?? '').toString();
    final mention = (story['mention'] ?? '').toString();
    final bgIndex = (story['bg_index'] ?? 0) as int;
    final createdAt = story['created_at'] != null
        ? timeago.format(DateTime.parse(story['created_at'].toString()))
        : 'Just now';

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: GestureDetector(
          onTapUp: (d) {
            final w = MediaQuery.of(context).size.width;
            if (d.globalPosition.dx < w * 0.32) {
              _prevStory();
            } else {
              _nextStory();
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (mediaType == 'text')
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors:
                          _storyGradients[bgIndex % _storyGradients.length],
                    ),
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        caption,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: fbWhite,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                )
              else if (mediaType == 'video' &&
                  _videoController != null &&
                  _videoController!.value.isInitialized)
                Center(
                  child: AspectRatio(
                    aspectRatio: _videoController!.value.aspectRatio,
                    child: VideoPlayer(_videoController!),
                  ),
                )
              else if (mediaUrl.isNotEmpty)
                Image.network(mediaUrl, fit: BoxFit.contain),
              if (sticker.isNotEmpty)
                Center(
                  child: Text(sticker, style: const TextStyle(fontSize: 64)),
                ),
              if (mediaType != 'text' && caption.isNotEmpty)
                Positioned(
                  bottom: 110,
                  left: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      caption,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: fbWhite, fontSize: 16),
                    ),
                  ),
                ),
              Positioned(
                top: 8,
                left: 10,
                right: 10,
                child: Column(
                  children: [
                    Row(
                      children: List.generate(widget.stories.length, (i) {
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: AnimatedBuilder(
                              animation: _progressController,
                              builder: (_, __) => LinearProgressIndicator(
                                value: i < _currentIndex
                                    ? 1.0
                                    : (i == _currentIndex
                                        ? _progressController.value
                                        : 0.0),
                                backgroundColor: Colors.white30,
                                valueColor:
                                    const AlwaysStoppedAnimation<Color>(fbWhite),
                                minHeight: 3,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 18,
                          backgroundColor: fbBlue,
                          child: Icon(Icons.person, color: fbWhite),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$author  •  $createdAt',
                                style: const TextStyle(
                                  color: fbWhite,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              if (musicTitle.isNotEmpty)
                                Text(
                                  '🎵 $musicTitle',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              if (mention.isNotEmpty)
                                Text(
                                  '@$mention',
                                  style: const TextStyle(
                                    color: Colors.lightBlueAccent,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close,
                            color: fbWhite,
                            size: 28,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              ..._floatingEmojis.map(
                (e) => Positioned(
                  bottom: 120,
                  right: 30,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 180),
                    duration: const Duration(milliseconds: 1300),
                    builder: (_, val, child) =>
                        Transform.translate(offset: Offset(0, -val), child: child),
                    child: Text(e, style: const TextStyle(fontSize: 40)),
                  ),
                ),
              ),
              Positioned(
                bottom: 12,
                left: 10,
                right: 10,
                child: Column(
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _openViewers,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.visibility,
                                  color: fbWhite,
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '$_viewsCount',
                                  style: const TextStyle(
                                    color: fbWhite,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: _openComments,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.comment,
                                  color: fbWhite,
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '$_commentsCount',
                                  style: const TextStyle(
                                    color: fbWhite,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          ..._quickReactions.map(
                            (emoji) => GestureDetector(
                              onTap: () => _sendReaction(emoji),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  emoji,
                                  style: const TextStyle(fontSize: 28),
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const CircleAvatar(
                              radius: 15,
                              backgroundColor: Colors.white24,
                              child: Icon(
                                Icons.add,
                                color: fbWhite,
                                size: 18,
                              ),
                            ),
                            onPressed: _openAllEmojis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
