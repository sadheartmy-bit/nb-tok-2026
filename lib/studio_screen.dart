import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StudioScreen extends StatefulWidget {
  final String initialMode; // 'reel', 'video', 'story', 'note', 'camera'
  const StudioScreen({super.key, this.initialMode = 'reel'});

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  final _supabase = Supabase.instance.client;
  final _picker = ImagePicker();
  final _audioPlayer = AudioPlayer();
  final _captionController = TextEditingController();
  final _musicSearchController = TextEditingController();

  late String _mode;
  int _selectedDuration = 30; // 15, 30, 60, 90, 0 (Unlimited)
  File? _selectedFile;
  bool _isVideo = false;
  bool _isUploading = false;

  // Music State
  List<Map<String, String>> _musicList = [];
  bool _isLoadingMusic = false;
  String? _playingUrl;
  Map<String, String>? _selectedMusic;
  String _selectedCategory = 'Trending';

  final List<String> _categories = [
    'Trending',
    'Nepali Hits',
    'Hindi Songs',
    'English Pop',
    'Funny Sounds',
  ];

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    if (_mode == 'video') {
      _selectedDuration = 0; // Unlimited
    }
    _fetchMusic('trending hits 2026');
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _captionController.dispose();
    _musicSearchController.dispose();
    super.dispose();
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  Future<void> _fetchMusic(String query) async {
    if (query.trim().isEmpty) return;
    setState(() => _isLoadingMusic = true);
    try {
      final uri = Uri.parse(
        'https://apple.com{Uri.encodeComponent(query)}&media=music&limit=25',
      );
      final response = await http.get(uri);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final results = (data['results'] as List?) ?? [];
        final parsed = results
            .where((item) => item['previewUrl'] != null)
            .map<Map<String, String>>((item) => {
                  'title': (item['trackName'] ?? 'Unknown Track').toString(),
                  'artist': (item['artistName'] ?? 'Artist').toString(),
                  'url': item['previewUrl'].toString(),
                  'cover': (item['artworkUrl100'] ?? '').toString(),
                })
            .toList();
        if (mounted) {
          setState(() {
            _musicList = parsed;
            _isLoadingMusic = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingMusic = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingMusic = false);
    }
  }

  Future<void> _togglePreviewMusic(String url) async {
    if (_playingUrl == url) {
      await _audioPlayer.stop();
      setState(() => _playingUrl = null);
    } else {
      await _audioPlayer.stop();
      await _audioPlayer.play(UrlSource(url));
      setState(() => _playingUrl = url);
    }
  }

  Future<void> _recordVideoWithCamera() async {
    if (_selectedMusic != null) {
      await _audioPlayer.play(UrlSource(_selectedMusic!['url']!));
      setState(() => _playingUrl = _selectedMusic!['url']);
    }
    final picked = await _picker.pickVideo(
      source: ImageSource.camera,
      maxDuration: _selectedDuration > 0
          ? Duration(seconds: _selectedDuration)
          : const Duration(minutes: 30),
    );
    await _audioPlayer.stop();
    setState(() => _playingUrl = null);

    if (picked != null) {
      setState(() {
        _selectedFile = File(picked.path);
        _isVideo = true;
      });
    }
  }

  Future<void> _takePhotoWithCamera() async {
    final picked = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85);
    if (picked != null) {
      setState(() {
        _selectedFile = File(picked.path);
        _isVideo = false;
      });
    }
  }

  Future<void> _pickFromGallery({required bool video}) async {
    final picked = video
        ? await _picker.pickVideo(source: ImageSource.gallery)
        : await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked != null) {
      setState(() {
        _selectedFile = File(picked.path);
        _isVideo = video;
      });
    }
  }
  Future<void> _publishCreation() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      _showSnack('Please log in first.', isError: true);
      return;
    }
    final caption = _captionController.text.trim();
    if (_mode != 'note' && _selectedFile == null) {
      _showSnack('Please record or select a photo/video first.', isError: true);
      return;
    }
    if (_mode == 'note' && caption.isEmpty) {
      _showSnack('Please write something for your Note.', isError: true);
      return;
    }

    setState(() => _isUploading = true);
    try {
      String? publicUrl;
      if (_selectedFile != null) {
        final ext = _selectedFile!.path.split('.').last;
        final fileName = '${user.id}_${DateTime.now().millisecondsSinceEpoch}.$ext';
        await _supabase.storage.from('post_images').upload(fileName, _selectedFile!);
        publicUrl = _supabase.storage.from('post_images').getPublicUrl(fileName);
      }

      if (_mode == 'story') {
        await _supabase.from('stories').insert({
          'user_id': user.id,
          'author_name': user.userMetadata?['full_name'] ?? user.email,
          'media_url': publicUrl,
          'caption': caption,
        });
      } else {
        await _supabase.from('posts').insert({
          'user_id': user.id,
          'author_email': user.userMetadata?['full_name'] ?? user.email,
          'content': caption,
          'image_url': _isVideo ? null : publicUrl,
          'video_url': _isVideo ? publicUrl : null,
          'music_title': _selectedMusic?['title'],
          'music_url': _selectedMusic?['url'],
          'post_type': _mode,
          'likes_count': 0,
        });
      }

      if (mounted) {
        _showSnack('Published successfully!');
        Navigator.pop(context, true);
      }
    } catch (e) {
      _showSnack('Upload failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_getTitle()),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1877F2),
                foregroundColor: Colors.white,
              ),
              onPressed: _isUploading ? null : _publishCreation,
              child: _isUploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Post', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildModeSelector(),
            const SizedBox(height: 12),
            if (_mode == 'reel' || _mode == 'camera') _buildDurationSelector(),
            if (_mode != 'note') _buildMediaPreviewAndButtons(),
            const SizedBox(height: 14),
            TextField(
              controller: _captionController,
              maxLines: _mode == 'note' ? 4 : 2,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: _mode == 'note'
                    ? 'Share a quick thought or note with friends...'
                    : 'Write a caption, hashtags...',
                hintStyle: const TextStyle(color: Colors.white54),
                filled: true,
                fillColor: Colors.grey.shade900,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            if (_mode != 'note') ...[
              const SizedBox(height: 16),
              _buildMusicStudioSection(),
            ],
          ],
        ),
      ),
    );
  }

  String _getTitle() {
    switch (_mode) {
      case 'reel':
        return 'Create Reel';
      case 'video':
        return 'Upload Long Video';
      case 'story':
        return 'Create 24h Story';
      case 'note':
        return 'Share a Note';
      default:
        return 'NB Tok Camera';
    }
  }
  Widget _buildModeSelector() {
    final modes = [
      {'id': 'reel', 'label': 'Reel'},
      {'id': 'video', 'label': 'Long Video'},
      {'id': 'story', 'label': 'Story'},
      {'id': 'note', 'label': 'Note'},
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: modes.map((m) {
          final isSelected = _mode == m['id'];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(m['label']!),
              selected: isSelected,
              selectedColor: const Color(0xFF1877F2),
              labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.white70),
              backgroundColor: Colors.grey.shade900,
              onSelected: (_) => setState(() {
                _mode = m['id']!;
                _selectedDuration = _mode == 'video' ? 0 : 30;
              }),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildDurationSelector() {
    final durations = [
      {'sec': 15, 'label': '15s'},
      {'sec': 30, 'label': '30s'},
      {'sec': 60, 'label': '60s'},
      {'sec': 90, 'label': '90s'},
      {'sec': 0, 'label': 'Unlimited'},
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: durations.map((d) {
          final sec = d['sec'] as int;
          final isSelected = _selectedDuration == sec;
          return InkWell(
            onTap: () => setState(() => _selectedDuration = sec),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected ? Colors.redAccent : Colors.grey.shade900,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                d['label'] as String,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMediaPreviewAndButtons() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade900,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          if (_selectedFile != null) ...[
            if (!_isVideo)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(_selectedFile!, height: 240, width: double.infinity, fit: BoxFit.cover),
              )
            else
              Container(
                height: 160,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.videocam, color: Colors.greenAccent, size: 48),
                    const SizedBox(height: 8),
                    Text(
                      'Video Ready: ${_selectedFile!.path.split('/').last}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
                onPressed: _recordVideoWithCamera,
                icon: const Icon(Icons.videocam),
                label: Text(_selectedDuration > 0 ? 'Record ${_selectedDuration}s Video' : 'Record Video'),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent, foregroundColor: Colors.white),
                onPressed: _takePhotoWithCamera,
                icon: const Icon(Icons.camera_alt),
                label: const Text('Take Photo'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => _pickFromGallery(video: true),
                icon: const Icon(Icons.video_library),
                label: const Text('Gallery Video'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => _pickFromGallery(video: false),
                icon: const Icon(Icons.photo_library),
                label: const Text('Gallery Photo'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMusicStudioSection() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade900,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.music_note, color: Colors.pinkAccent),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Global Music & Funny Sounds',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
              if (_selectedMusic != null)
                TextButton(
                  onPressed: () => setState(() => _selectedMusic = null),
                  child: const Text('Remove', style: TextStyle(color: Colors.redAccent)),
                ),
            ],
          ),
          if (_selectedMusic != null)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.pinkAccent.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Selected Sound: ${_selectedMusic!['title']} - ${_selectedMusic!['artist']}',
                style: const TextStyle(color: Colors.pinkAccent, fontWeight: FontWeight.bold),
              ),
            ),
          TextField(
            controller: _musicSearchController,
            style: const TextStyle(color: Colors.white),
            onSubmitted: _fetchMusic,
            decoration: InputDecoration(
              hintText: 'Search Nepali, Hindi, English, Funny sounds...',
              hintStyle: const TextStyle(color: Colors.white54, fontSize: 13),
              prefixIcon: const Icon(Icons.search, color: Colors.white54),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward, color: Colors.pinkAccent),
                onPressed: () => _fetchMusic(_musicSearchController.text),
              ),
              filled: true,
              fillColor: Colors.black54,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _categories.map((cat) {
                final isSel = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    label: Text(cat, style: TextStyle(color: isSel ? Colors.white : Colors.white70, fontSize: 12)),
                    backgroundColor: isSel ? Colors.pinkAccent : Colors.black54,
                    onPressed: () {
                      setState(() => _selectedCategory = cat);
                      _fetchMusic(cat);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          if (_isLoadingMusic)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _musicList.length > 10 ? 10 : _musicList.length,
              itemBuilder: (context, index) {
                final track = _musicList[index];
                final url = track['url']!;
                final isPlaying = _playingUrl == url;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: IconButton(
                    icon: Icon(isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
                        color: Colors.pinkAccent, size: 34),
                    onPressed: () => _togglePreviewMusic(url),
                  ),
                  title: Text(track['title']!,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
                  subtitle: Text(track['artist']!,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54)),
                  trailing: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1877F2), foregroundColor: Colors.white),
                    onPressed: () {
                      _audioPlayer.stop();
                      setState(() {
                        _playingUrl = null;
                        _selectedMusic = track;
                      });
                      _showSnack('Sound added! Now record or select photo/video.');
                    },
                    child: const Text('Use'),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
