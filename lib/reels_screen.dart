import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'comment_screen.dart';
import 'studio_screen.dart';

class ReelsScreen extends StatefulWidget {
  final List<Map<String, dynamic>>? initialReels;
  final int initialIndex;

  const ReelsScreen({
    super.key,
    this.initialReels,
    this.initialIndex = 0,
  });

  @override
  State<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends State<ReelsScreen> {
  final _supabase = Supabase.instance.client;
  late PageController _pageController;
  List<Map<String, dynamic>> _reels = [];
  final Set<String> _likedIds = {};
  bool _isLoading = true;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
    if (widget.initialReels != null && widget.initialReels!.isNotEmpty) {
      _reels = List<Map<String, dynamic>>.from(widget.initialReels!);
      _isLoading = false;
    } else {
      _loadReels();
    }
  }

  Future<void> _loadReels() async {
    setState(() => _isLoading = true);
    try {
      final res = await _supabase
          .from('posts')
          .select()
          .not('video_url', 'is', null)
          .order('created_at', ascending: false)
          .limit(30);

      if (mounted) {
        setState(() {
          _reels = List<Map<String, dynamic>>.from(res)
              .where((p) => (p['video_url'] ?? '').toString().isNotEmpty)
              .toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleLike(Map<String, dynamic> reel) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    final String id = reel['id'].toString();
    final bool isLiked = _likedIds.contains(id);
    final int current = int.tryParse((reel['likes_count'] ?? 0).toString()) ?? 0;
    final int updated = isLiked ? (current > 0 ? current - 1 : 0) : current + 1;

    setState(() {
      if (isLiked) {
        _likedIds.remove(id);
      } else {
        _likedIds.add(id);
      }
      reel['likes_count'] = updated;
    });

    try {
      await _supabase
          .from('posts')
          .update({'likes_count': updated}).eq('id', id);
    } catch (_) {}
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(color: Colors.white),
            )
          else if (_reels.isEmpty)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.video_library_outlined,
                    color: Colors.white54,
                    size: 56,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No Reels yet',
                    style: TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1877F2),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const StudioScreen(initialMode: 'reel'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.videocam),
                    label: const Text('Create Reel'),
                  ),
                ],
              ),
            )
          else
            PageView.builder(
              controller: _pageController,
              scrollDirection: Axis.vertical,
              itemCount: _reels.length,
              itemBuilder: (context, index) {
                final reel = _reels[index];
                final id = reel['id'].toString();
                return _ReelVideoPage(
                  reel: reel,
                  isLiked: _likedIds.contains(id),
                  isMuted: _isMuted,
                  onToggleMute: () => setState(() => _isMuted = !_isMuted),
                  onToggleLike: () => _toggleLike(reel),
                  onOpenComments: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CommentScreen(postId: id),
                      ),
                    );
                  },
                );
              },
            ),

          // Top Bar: Back, Reels Title, Camera Button
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white, size: 26),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Text(
                    'Reels',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 26),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const StudioScreen(initialMode: 'reel'),
                        ),
                      );
                    },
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
class _ReelVideoPage extends StatefulWidget {
  final Map<String, dynamic> reel;
  final bool isLiked;
  final bool isMuted;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleLike;
  final VoidCallback onOpenComments;

  const _ReelVideoPage({
    required this.reel,
    required this.isLiked,
    required this.isMuted,
    required this.onToggleMute,
    required this.onToggleLike,
    required this.onOpenComments,
  });

  @override
  State<_ReelVideoPage> createState() => _ReelVideoPageState();
}

class _ReelVideoPageState extends State<_ReelVideoPage> {
  VideoPlayerController? _controller;
  bool _isReady = false;
  bool _isPaused = false;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    final String url = (widget.reel['video_url'] ?? '').toString();
    if (url.isEmpty) return;

    final ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
    _controller = ctrl;
    try {
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.setVolume(widget.isMuted ? 0.0 : 1.0);
      await ctrl.play();
      if (mounted) {
        setState(() => _isReady = true);
      }
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant _ReelVideoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isMuted != widget.isMuted && _controller != null) {
      _controller!.setVolume(widget.isMuted ? 0.0 : 1.0);
    }
  }

  void _togglePlayPause() {
    if (_controller == null || !_isReady) return;
    setState(() {
      if (_controller!.value.isPlaying) {
        _controller!.pause();
        _isPaused = true;
      } else {
        _controller!.play();
        _isPaused = false;
      }
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String author =
        (widget.reel['author_email'] ?? 'NB Tok Creator').toString();
    final String caption = (widget.reel['content'] ?? '').toString();
    final String music =
        (widget.reel['music_title'] ?? 'Original Audio').toString();
    final int likes =
        int.tryParse((widget.reel['likes_count'] ?? 0).toString()) ?? 0;

    return GestureDetector(
      onTap: _togglePlayPause,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_isReady && _controller != null)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _controller!.value.size.width,
                height: _controller!.value.size.height,
                child: VideoPlayer(_controller!),
              ),
            )
          else
            const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),

          if (_isPaused)
            Center(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.black45,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 48,
                ),
              ),
            ),

          // Right Action Buttons (Like, Comment, Share, Mute)
          Positioned(
            right: 12,
            bottom: 36,
            child: Column(
              children: [
                _actionBtn(
                  icon: widget.isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: widget.isLiked ? Colors.redAccent : Colors.white,
                  label: '$likes',
                  onTap: widget.onToggleLike,
                ),
                const SizedBox(height: 18),
                _actionBtn(
                  icon: Icons.chat_bubble_outline_rounded,
                  color: Colors.white,
                  label: 'Comment',
                  onTap: widget.onOpenComments,
                ),
                const SizedBox(height: 18),
                _actionBtn(
                  icon: Icons.share_rounded,
                  color: Colors.white,
                  label: 'Share',
                  onTap: () {
                    Share.share(
                      'Watch this Reel by $author on NB Tok Global: ${widget.reel['video_url'] ?? ''}',
                    );
                  },
                ),
                const SizedBox(height: 18),
                _actionBtn(
                  icon: widget.isMuted
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  color: Colors.white,
                  label: widget.isMuted ? 'Muted' : 'Sound',
                  onTap: widget.onToggleMute,
                ),
              ],
            ),
          ),

          // Bottom Left Creator Info & Music Pill
          Positioned(
            left: 14,
            right: 84,
            bottom: 32,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 18,
                      backgroundColor: Color(0xFF1877F2),
                      child: Icon(Icons.person, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                if (caption.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.music_note,
                        color: Colors.white,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          music,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionBtn({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
