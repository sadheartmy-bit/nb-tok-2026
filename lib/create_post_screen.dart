import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  static const Color fbBg = Color(0xFFF0F2F5);
  static const Color fbWhite = Color(0xFFFFFFFF);
  static const Color fbBlue = Color(0xFF1877F2);
  static const Color fbText = Color(0xFF050505);
  static const Color fbSubText = Color(0xFF65676B);

  final _supabase = Supabase.instance.client;
  final _picker = ImagePicker();
  final _audioPlayer = AudioPlayer();
  final _contentController = TextEditingController();

  File? _selectedFile;
  bool _isVideo = false;
  VideoPlayerController? _videoController;
  bool _isPosting = false;

  String _privacy = 'Public';
  String _taggedPeople = '';
  String _location = '';
  String _autoDetectedPlace = '';
  bool _detectingLocation = false;
  String _feeling = '';
  bool _allowComments = true;
  int _selectedBgIndex = 0;

  Map<String, String>? _selectedMusic;
  List<Map<String, String>> _forYouSongs = [];

  final List<Color> _bgColors = [
    Colors.white,
    const Color(0xFF1877F2),
    const Color(0xFFE91E63),
    const Color(0xFF673AB7),
    const Color(0xFF009688),
    const Color(0xFFFF5722),
  ];

  final List<String> _feelingsList = [
    '😊 Happy',
    '🥰 Blessed',
    '🤩 Excited',
    '😎 Cool',
    '😢 Sad',
    '🙏 Grateful',
    '✈️ Traveling',
    '🎵 Listening to Music',
  ];

  @override
  void initState() {
    super.initState();
    _loadForYouSongs();
    _restorePostDraft();
    _detectCurrentLocation(applyImmediately: false);
  }

  @override
  void dispose() {
    _contentController.dispose();
    _videoController?.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _restorePostDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('nb_tok_active_draft');
    if (raw != null && mounted) {
      final data = jsonDecode(raw);
      if (data['mode'] == 'post' &&
          (data['text'] ?? '').toString().isNotEmpty) {
        setState(() => _contentController.text = data['text'].toString());
      }
    }
  }

  Future<void> _autoSaveDraft(String text) async {
    final prefs = await SharedPreferences.getInstance();
    if (text.trim().isEmpty && _selectedFile == null) {
      await prefs.remove('nb_tok_active_draft');
    } else {
      await prefs.setString(
        'nb_tok_active_draft',
        jsonEncode({'mode': 'post', 'text': text}),
      );
    }
  }

  Future<void> _detectCurrentLocation({required bool applyImmediately}) async {
    if (_autoDetectedPlace.isNotEmpty && applyImmediately) {
      setState(() => _location = _autoDetectedPlace);
      return;
    }
    setState(() => _detectingLocation = true);
    try {
      const String geoUrl = 'https://ipapi.co' '/json/';
      final res = await http.get(Uri.parse(geoUrl));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final city = (data['city'] ?? '').toString();
        final region = (data['region'] ?? '').toString();
        final country = (data['country_name'] ?? '').toString();
        final parts =
            [city, region, country].where((s) => s.isNotEmpty).toSet().toList();
        final place = parts.join(', ');
        if (place.isNotEmpty && mounted) {
          setState(() {
            _autoDetectedPlace = place;
            if (applyImmediately) _location = place;
          });
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _detectingLocation = false);
  }

  Future<void> _loadForYouSongs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('nb_tok_for_you_songs');
    if (raw != null && mounted) {
      final List decoded = jsonDecode(raw);
      setState(() {
        _forYouSongs = decoded.map((e) => Map<String, String>.from(e)).toList();
      });
    }
  }

  Future<void> _saveToForYou(Map<String, String> song) async {
    _forYouSongs.removeWhere((s) => s['title'] == song['title']);
    _forYouSongs.insert(0, song);
    if (_forYouSongs.length > 20) _forYouSongs = _forYouSongs.sublist(0, 20);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('nb_tok_for_you_songs', jsonEncode(_forYouSongs));
  }

  Future<void> _setMedia(File file, {required bool isVideo}) async {
    await _videoController?.dispose();
    _videoController = null;
    _selectedFile = file;
    _isVideo = isVideo;
    _selectedBgIndex = 0;
    if (isVideo) {
      _videoController = VideoPlayerController.file(file);
      await _videoController!.initialize();
      await _videoController!.setLooping(true);
      await _videoController!.play();
    }
    if (mounted) setState(() {});
  }

  Future<void> _pickGallery({required bool isVideo}) async {
    final picked = isVideo
        ? await _picker.pickVideo(source: ImageSource.gallery)
        : await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked != null) await _setMedia(File(picked.path), isVideo: isVideo);
  }

  Future<void> _openLiveCamera() async {
    final res = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const _PostCameraPage()),
    );
    if (res != null && res['file'] != null) {
      await _setMedia(res['file'] as File, isVideo: res['isVideo'] as bool);
    }
  }
  void _openMusicSheet() {
    String tab = 'Trending';
    String query = '';
    List<Map<String, String>> tracks = [];
    bool loading = true;
    bool initialized = false;

    Future<void> fetchTracks(String term, StateSetter setModal) async {
      setModal(() => loading = true);
      try {
        final q = term.trim().isEmpty ? 'top hits viral' : term.trim();
        final String apiUrl =
            'https://apple.com' '/search?term=${Uri.encodeComponent(q)}&media=music&limit=25';
        final res = await http.get(Uri.parse(apiUrl));
        if (res.statusCode == 200) {
          final items = (jsonDecode(res.body)['results'] as List?) ?? [];
          setModal(() {
            tracks = items
                .map<Map<String, String>>((e) => {
                      'title': (e['trackName'] ?? 'Track').toString(),
                      'artist': (e['artistName'] ?? 'Artist').toString(),
                      'url': (e['previewUrl'] ?? '').toString(),
                    })
                .where((m) => m['url']!.isNotEmpty)
                .toList();
          });
        }
      } catch (_) {}
      setModal(() => loading = false);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModal) {
          if (!initialized) {
            initialized = true;
            fetchTracks('top hits viral', setModal);
          }
          final list = (tab == 'For You' && query.isEmpty) ? _forYouSongs : tracks;
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.74,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Add Music',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: TextField(
                    onChanged: (v) {
                      setModal(() => query = v);
                      fetchTracks(v, setModal);
                    },
                    decoration: InputDecoration(
                      hintText: 'Search songs or sounds...',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: fbBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: ['Trending', 'For You']
                      .map((t) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: ChoiceChip(
                              label: Text(t),
                              selected: tab == t && query.isEmpty,
                              onSelected: (_) {
                                setModal(() {
                                  tab = t;
                                  query = '';
                                });
                                if (t == 'Trending') {
                                  fetchTracks('top hits viral', setModal);
                                }
                              },
                            ),
                          ))
                      .toList(),
                ),
                Expanded(
                  child: loading && list.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : list.isEmpty
                          ? const Center(
                              child: Text(
                                  'Play or use songs to build your For You list'),
                            )
                          : ListView.builder(
                              itemCount: list.length,
                              itemBuilder: (_, i) {
                                final s = list[i];
                                return ListTile(
                                  leading: const CircleAvatar(
                                    backgroundColor: fbBg,
                                    child: Icon(Icons.music_note, color: fbBlue),
                                  ),
                                  title: Text(s['title']!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis),
                                  subtitle: Text(s['artist']!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis),
                                  onTap: () async {
                                    await _audioPlayer.stop();
                                    await _audioPlayer.play(UrlSource(s['url']!));
                                    await _saveToForYou(s);
                                  },
                                  trailing: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: fbBlue,
                                      foregroundColor: fbWhite,
                                    ),
                                    onPressed: () async {
                                      await _saveToForYou(s);
                                      setState(() => _selectedMusic = s);
                                      await _audioPlayer.play(UrlSource(s['url']!));
                                      if (mounted) Navigator.pop(ctx);
                                    },
                                    child: const Text('Use'),
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _handleExit() async {
    final hasWork = _contentController.text.trim().isNotEmpty ||
        _selectedFile != null ||
        _selectedMusic != null;
    if (!hasWork) {
      await _audioPlayer.stop();
      if (mounted) Navigator.pop(context);
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text(
              'Want to finish your post later?',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.bookmark_outline),
            title: const Text('Save as draft'),
            onTap: () async {
              await _autoSaveDraft(_contentController.text);
              await _audioPlayer.stop();
              if (mounted) {
                Navigator.pop(ctx);
                Navigator.pop(context);
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.red),
            title: const Text('Discard post', style: TextStyle(color: Colors.red)),
            onTap: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('nb_tok_active_draft');
              await _audioPlayer.stop();
              if (mounted) {
                Navigator.pop(ctx);
                Navigator.pop(context);
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit, color: fbBlue),
            title:
                const Text('Continue editing', style: TextStyle(color: fbBlue)),
            onTap: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }

  Future<void> _publishPost() async {
    final text = _contentController.text.trim();
    if (text.isEmpty && _selectedFile == null) return;
    setState(() => _isPosting = true);
    try {
      final user = _supabase.auth.currentUser!;
      String? url;
      if (_selectedFile != null) {
        final ext = _selectedFile!.path.split('.').last;
        final name = '${user.id}_${DateTime.now().millisecondsSinceEpoch}.$ext';
        await _supabase.storage.from('post_images').upload(name, _selectedFile!);
        url = _supabase.storage.from('post_images').getPublicUrl(name);
      }

      String caption =
          text.isEmpty ? (_isVideo ? 'Shared a video' : 'Shared a photo') : text;
      if (_feeling.isNotEmpty) caption += ' — $_feeling';
      if (_taggedPeople.isNotEmpty) caption += ' with $_taggedPeople';
      if (_location.isNotEmpty) caption += ' at $_location';

      await _supabase.from('posts').insert({
        'user_id': user.id,
        'content': caption,
        'author_email':
            user.userMetadata?['full_name'] ?? user.email ?? 'NB Tok User',
        'image_url': _isVideo ? null : url,
        'video_url': _isVideo ? url : null,
        'music_title': _selectedMusic?['title'],
        'music_url': _selectedMusic?['url'],
        'privacy': _privacy,
        'likes_count': 0,
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('nb_tok_active_draft');
      await _audioPlayer.stop();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Post failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _supabase.auth.currentUser;
    final userName =
        user?.userMetadata?['full_name'] ?? user?.email ?? 'NB Tok User';
    final bool hasColoredBg = _selectedFile == null && _selectedBgIndex > 0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleExit();
      },
      child: Scaffold(
        backgroundColor: fbWhite,
        appBar: AppBar(
          backgroundColor: fbWhite,
          foregroundColor: fbText,
          elevation: 0.5,
          leading:
              IconButton(icon: const Icon(Icons.close), onPressed: _handleExit),
          title: const Text('Create post',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12, top: 8, bottom: 8),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: fbBlue, foregroundColor: fbWhite),
                onPressed: _isPosting ? null : _publishPost,
                child: Text(_isPosting ? 'Posting...' : 'Post',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                      radius: 22,
                      backgroundColor: fbBlue,
                      child: Icon(Icons.person, color: fbWhite)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _feeling.isEmpty
                              ? userName.toString()
                              : '$userName — $_feeling',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        if (_location.isNotEmpty)
                          Text('📍 $_location',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: fbBlue,
                                  fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () => showModalBottomSheet(
                            context: context,
                            backgroundColor: fbWhite,
                            builder: (ctx) => Column(
                              mainAxisSize: MainAxisSize.min,
                              children: ['Public', 'Followers', 'Only Me']
                                  .map((p) => ListTile(
                                        leading: Icon(
                                            p == 'Only Me'
                                                ? Icons.lock
                                                : (p == 'Followers'
                                                    ? Icons.group
                                                    : Icons.public),
                                            color: fbBlue),
                                        title: Text(p),
                                        onTap: () {
                                          setState(() => _privacy = p);
                                          Navigator.pop(ctx);
                                        },
                                      ))
                                  .toList(),
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                                color: fbBg,
                                borderRadius: BorderRadius.circular(6)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                    _privacy == 'Only Me'
                                        ? Icons.lock
                                        : (_privacy == 'Followers'
                                            ? Icons.group
                                            : Icons.public),
                                    size: 13,
                                    color: fbSubText),
                                const SizedBox(width: 4),
                                Text('$_privacy ▼',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: fbSubText)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    hasColoredBg ? const EdgeInsets.all(20) : EdgeInsets.zero,
                decoration: BoxDecoration(
                    color: _bgColors[_selectedBgIndex],
                    borderRadius: BorderRadius.circular(12)),
                child: TextField(
                  controller: _contentController,
                  onChanged: _autoSaveDraft,
                  maxLines: hasColoredBg ? 5 : 4,
                  textAlign: hasColoredBg ? TextAlign.center : TextAlign.start,
                  style: TextStyle(
                      fontSize: hasColoredBg ? 22 : 18,
                      fontWeight:
                          hasColoredBg ? FontWeight.bold : FontWeight.normal,
                      color: hasColoredBg ? Colors.white : fbText),
                  decoration: InputDecoration(
                      hintText: "What's on your mind?",
                      hintStyle: TextStyle(
                          color: hasColoredBg ? Colors.white70 : fbSubText),
                      border: InputBorder.none),
                ),
              ),
              if (_selectedFile == null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _bgColors.length,
                    itemBuilder: (_, i) => GestureDetector(
                      onTap: () => setState(() => _selectedBgIndex = i),
                      child: Container(
                        width: 30,
                        height: 30,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                            color: _bgColors[i],
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                                color: _selectedBgIndex == i
                                    ? fbBlue
                                    : Colors.grey.shade400,
                                width: 2)),
                      ),
                    ),
                  ),
                ),
              ],
              if (_selectedMusic != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Chip(
                    avatar:
                        const Icon(Icons.music_note, color: fbBlue, size: 18),
                    label: Text(
                        '${_selectedMusic!['title']} • ${_selectedMusic!['artist']}'),
                    onDeleted: () async {
                      await _audioPlayer.stop();
                      setState(() => _selectedMusic = null);
                    },
                  ),
                ),
              if (_selectedFile != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _isVideo &&
                                _videoController != null &&
                                _videoController!.value.isInitialized
                            ? AspectRatio(
                                aspectRatio: _videoController!.value.aspectRatio,
                                child: VideoPlayer(_videoController!))
                            : Image.file(_selectedFile!,
                                width: double.infinity, fit: BoxFit.cover),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: CircleAvatar(
                          backgroundColor: Colors.black54,
                          child: IconButton(
                            icon: const Icon(Icons.close, color: fbWhite),
                            onPressed: () async {
                              await _videoController?.dispose();
                              setState(() {
                                _selectedFile = null;
                                _videoController = null;
                              });
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 28),
              ListTile(
                  leading: const Icon(Icons.camera_alt, color: fbBlue),
                  title: const Text('Camera (Photo & Video)',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: _openLiveCamera),
              ListTile(
                  leading: const Icon(Icons.photo_library, color: Colors.green),
                  title: const Text('Photo from Gallery',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () => _pickGallery(isVideo: false)),
              ListTile(
                  leading: const Icon(Icons.video_library, color: Colors.purple),
                  title: const Text('Video from Gallery',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () => _pickGallery(isVideo: true)),
              ListTile(
                  leading: const Icon(Icons.music_note, color: Colors.orange),
                  title: const Text('Music',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: _openMusicSheet),
              ListTile(
                leading: const Icon(Icons.location_on, color: Colors.red),
                title: Text(
                  _location.isNotEmpty
                      ? _location
                      : (_detectingLocation
                          ? 'Detecting location...'
                          : (_autoDetectedPlace.isNotEmpty
                              ? 'Add location ($_autoDetectedPlace)'
                              : 'Add location')),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                trailing: _location.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() => _location = ''))
                    : const Icon(Icons.my_location, color: fbBlue, size: 20),
                onTap: () => _detectCurrentLocation(applyImmediately: true),
              ),
              ListTile(
                leading: const Icon(Icons.emoji_emotions, color: Colors.amber),
                title: Text(_feeling.isEmpty ? 'Feeling / Activity' : _feeling,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => showModalBottomSheet(
                  context: context,
                  backgroundColor: fbWhite,
                  builder: (ctx) => ListView(
                    shrinkWrap: true,
                    children: _feelingsList
                        .map((f) => ListTile(
                              title: Text(f),
                              onTap: () {
                                setState(() => _feeling = f);
                                Navigator.pop(ctx);
                              },
                            ))
                        .toList(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.person_add, color: Colors.blue),
                title: Text(
                    _taggedPeople.isEmpty
                        ? 'Tag people'
                        : 'Tagged: $_taggedPeople',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  final c = TextEditingController(text: _taggedPeople);
                  showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                              title: const Text('Tag people'),
                              content: TextField(controller: c),
                              actions: [
                                TextButton(
                                    onPressed: () {
                                      setState(
                                          () => _taggedPeople = c.text.trim());
                                      Navigator.pop(ctx);
                                    },
                                    child: const Text('Done'))
                              ]));
                },
              ),
              SwitchListTile(
                secondary: const Icon(Icons.comment_outlined, color: fbSubText),
                title: const Text('Allow comments',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                value: _allowComments,
                onChanged: (v) => setState(() => _allowComments = v),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PostCameraPage extends StatefulWidget {
  const _PostCameraPage();

  @override
  State<_PostCameraPage> createState() => _PostCameraPageState();
}

class _PostCameraPageState extends State<_PostCameraPage> {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _camIdx = 0;
  bool _ready = false;
  bool _recording = false;

  @override
  void initState() {
    super.initState();
    _initCam();
  }

  Future<void> _initCam() async {
    _cameras = await availableCameras();
    if (_cameras.isNotEmpty) {
      _controller = CameraController(_cameras[_camIdx], ResolutionPreset.high,
          enableAudio: true);
      await _controller!.initialize();
      if (mounted) setState(() => _ready = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_ready && _controller != null)
              CameraPreview(_controller!)
            else
              const Center(child: CircularProgressIndicator()),
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Row(
                children: [
                  IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context)),
                  const Spacer(),
                  IconButton(
                    icon:
                        const Icon(Icons.flip_camera_ios, color: Colors.white),
                    onPressed: () async {
                      if (_cameras.length < 2) return;
                      _camIdx = (_camIdx + 1) % _cameras.length;
                      await _controller?.dispose();
                      setState(() => _ready = false);
                      await _initCam();
                    },
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: () async {
                      if (_controller == null) return;
                      final pic = await _controller!.takePicture();
                      if (mounted) {
                        Navigator.pop(
                            context, {'file': File(pic.path), 'isVideo': false});
                      }
                    },
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Photo'),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: _recording
                            ? Colors.red
                            : const Color(0xFF1877F2),
                        foregroundColor: Colors.white),
                    onPressed: () async {
                      if (_controller == null) return;
                      if (_recording) {
                        final vid = await _controller!.stopVideoRecording();
                        if (mounted) {
                          Navigator.pop(context,
                              {'file': File(vid.path), 'isVideo': true});
                        }
                      } else {
                        await _controller!.startVideoRecording();
                        setState(() => _recording = true);
                      }
                    },
                    icon: Icon(_recording ? Icons.stop : Icons.videocam),
                    label: Text(_recording ? 'Stop' : 'Video'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
