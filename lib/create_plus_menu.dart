import 'package:flutter/material.dart';
import 'create_post_screen.dart';
import 'studio_screen.dart';

class CreatePlusMenu extends StatelessWidget {
  final bool isGuest;
  final void Function(String action) onRequireLogin;
  final VoidCallback onContentCreated;

  const CreatePlusMenu({
    super.key,
    required this.isGuest,
    required this.onRequireLogin,
    required this.onContentCreated,
  });

  void _showLiveMessage(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F2F5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.videocam_rounded, color: Color(0xFFE41E3F), size: 26),
                  SizedBox(width: 6),
                  Text(
                    'LIVE',
                    style: TextStyle(
                      color: Color(0xFFE41E3F),
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              '1K Followers Required',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Reach 1,000 followers to go Live and connect with your audience in real time.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontSize: 14, height: 1.35),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1877F2),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Got It',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: PopupMenuButton<String>(
        position: PopupMenuPosition.under,
        offset: const Offset(0, 8),
        color: Colors.white,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onSelected: (val) async {
          if (val == 'live') {
            _showLiveMessage(context);
            return;
          }
          if (isGuest) {
            onRequireLogin('create content');
            return;
          }
          if (val == 'post') {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CreatePostScreen()),
            );
          } else {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => StudioScreen(initialMode: val)),
            );
          }
          onContentCreated();
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: 'post',
            child: Row(
              children: [
                Icon(Icons.edit_square, color: Color(0xFF45BD62), size: 22),
                SizedBox(width: 12),
                Text('Post', style: TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'story',
            child: Row(
              children: [
                Icon(Icons.auto_stories_rounded, color: Color(0xFF1877F2), size: 22),
                SizedBox(width: 12),
                Text('Story', style: TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'reel',
            child: Row(
              children: [
                Icon(Icons.movie_creation_rounded, color: Color(0xFFF3425F), size: 22),
                SizedBox(width: 12),
                Text('Reel', style: TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'video',
            child: Row(
              children: [
                Icon(Icons.video_library_rounded, color: Color(0xFFF7B928), size: 22),
                SizedBox(width: 12),
                Text('Video', style: TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'note',
            child: Row(
              children: [
                Icon(Icons.chat_bubble_rounded, color: Color(0xFF2ABBA7), size: 22),
                SizedBox(width: 12),
                Text('Note', style: TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'live',
            child: Row(
              children: [
                Icon(Icons.videocam_rounded, color: Color(0xFFE41E3F), size: 22),
                SizedBox(width: 12),
                Text('Live', style: TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
        child: const CircleAvatar(
          radius: 18,
          backgroundColor: Color(0xFFE4E6EB),
          child: Icon(Icons.add, color: Colors.black87, size: 22),
        ),
      ),
    );
  }
}
