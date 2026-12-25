import 'package:flutter/material.dart';
import 'create_post_screen.dart';
import 'studio_screen.dart';
import 'story_viewer_screen.dart';

class HomeTopSection extends StatelessWidget {
  final bool isGuest;
  final List<Map<String, dynamic>> stories;
  final Set<String> viewedStoryIds;
  final void Function(String action) onRequireLogin;
  final void Function(String storyId) onStorySeen;
  final VoidCallback onRefreshNeeded;

  const HomeTopSection({
    super.key,
    required this.isGuest,
    required this.stories,
    required this.viewedStoryIds,
    required this.onRequireLogin,
    required this.onStorySeen,
    required this.onRefreshNeeded,
  });

  void _openMediaChoiceSheet(BuildContext context) {
    if (isGuest) {
      onRequireLogin('share photos or videos');
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE7F3FF),
                  child: Icon(Icons.camera_alt_rounded, color: Color(0xFF1877F2)),
                ),
                title: const Text(
                  'Camera (Photo / Video)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text('Take a photo or record unlimited video'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const StudioScreen(initialMode: 'video'),
                    ),
                  );
                  onRefreshNeeded();
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE8F5E9),
                  child: Icon(Icons.photo_library_rounded, color: Color(0xFF45BD62)),
                ),
                title: const Text(
                  'Choose from Gallery',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text('Upload photos or videos from your phone'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CreatePostScreen()),
                  );
                  onRefreshNeeded();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sortedStories = [...stories]..sort((a, b) =>
        (viewedStoryIds.contains(a['id'].toString()) ? 1 : 0)
            .compareTo(viewedStoryIds.contains(b['id'].toString()) ? 1 : 0));

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 20,
                backgroundColor: Color(0xFF1877F2),
                child: Icon(Icons.person, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () async {
                    if (isGuest) {
                      onRequireLogin('create a post');
                      return;
                    }
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CreatePostScreen()),
                    );
                    onRefreshNeeded();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Text(
                      "What's on your mind?",
                      style: TextStyle(color: Colors.black87, fontSize: 15),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                icon: const Icon(
                  Icons.photo_library_rounded,
                  color: Color(0xFF45BD62),
                  size: 28,
                ),
                onPressed: () => _openMediaChoiceSheet(context),
              ),
            ],
          ),
        ),
        Container(
          height: 168,
          color: Colors.white,
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: sortedStories.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return InkWell(
                  onTap: () async {
                    if (isGuest) {
                      onRequireLogin('create a story');
                      return;
                    }
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const StudioScreen(initialMode: 'story'),
                      ),
                    );
                    onRefreshNeeded();
                  },
                  child: Container(
                    width: 100,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F2F5),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: Color(0xFF1877F2),
                          child: Icon(Icons.add, color: Colors.white, size: 24),
                        ),
                        SizedBox(height: 10),
                        Text(
                          'Create\nstory',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final story = sortedStories[index - 1];
              final storyId = story['id'].toString();
              final isSeen = viewedStoryIds.contains(storyId);
              final mediaUrl = (story['media_url'] ?? '').toString();

              return InkWell(
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StoryViewerScreen(
                        stories: sortedStories,
                        initialIndex: index - 1,
                        onStoryViewed: () => onStorySeen(storyId),
                      ),
                    ),
                  );
                  onRefreshNeeded();
                },
                child: Container(
                  width: 100,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1877F2),
                    borderRadius: BorderRadius.circular(14),
                    image: mediaUrl.isNotEmpty
                        ? DecorationImage(
                            image: NetworkImage(mediaUrl),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black26, Colors.black54],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSeen ? Colors.grey : const Color(0xFF1877F2),
                              width: 2.5,
                            ),
                          ),
                          child: const CircleAvatar(
                            radius: 14,
                            backgroundColor: Colors.white,
                            child: Icon(Icons.person, color: Color(0xFF1877F2), size: 18),
                          ),
                        ),
                        Text(
                          (story['author_name'] ?? 'Story').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
