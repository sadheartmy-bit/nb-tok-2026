import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'music_picker_sheet.dart';

class StudioScreen extends StatefulWidget {
  final String initialMode;
  const StudioScreen({super.key, this.initialMode = 'story'});

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  static const Color fbBg = Color(0xFFF0F2F5);
  static const Color fbWhite = Color(0xFFFFFFFF);
  static const Color fbBlue = Color(0xFF1877F2);
  static const Color fbText = Color(0xFF050505);

  final _supabase = Supabase.instance.client;
  final _picker = ImagePicker();
  final _audioPlayer = AudioPlayer();
  final _textStoryController = TextEditingController();

  late String _mode;
  String _activeView = 'picker';
  String _selectedPrivacy = 'Public';

  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;
  bool _isCameraReady = false;
  bool _isRecording = false;
  bool _isPaused = false;
  bool _isFlashOn = false;
  bool _isVideoCaptureMode = true;

  int _selectedTimer = 0;
  int _countdownValue = 0;
  Timer? _countdownTimer;

  int _maxReelSeconds = 15;
  int _recordingSeconds = 0;
  Timer? _recordDurationTimer;

  File? _mediaFile;
  bool _isVideo = false;
  VideoPlayerController? _videoController;

  int _bgGradientIndex = 0;
  final List<List<Color>> _storyGradients = [
    [const Color(0xFF1877F2), const Color(0xFF00C6FF)],
    [const Color(0xFFFF416C), const Color(0xFFFF4B2B)],
    [const Color(0xFF8E2DE2), const Color(0xFF4A00E0)],
    [const Color(0xFF11998E), const Color(0xFF38EF7D)],
    [const Color(0xFFF7971E), const Color(0xFFFFD200)],
  ];

  Map<String, String>? _selectedMusic;
  String _selectedEffect = 'Normal';
  String _overlayText = '';
  Offset _textOffset = const Offset(70, 180);
  Color _overlayTextColor = Colors.white;
  String _textFontStyle = 'Modern';
  int _textBgMode = 1;
  double _overlayTextSize = 22.0;
  bool _isTypingOnScreen = false;
  final _overlayTextController = TextEditingController();
  final _postCaptionController = TextEditingController();

  String _selectedSticker = '';
  Offset _stickerOffset = const Offset(140, 280);
  final double _stickerScale = 1.0;

  double _brightness = 0.0;
  double _trimStart = 0.0;
  double _trimEnd = 1.0;
  String _activeEditTab = 'Trim';
  bool _isSquareCrop = false;
  bool _isUploading = false;

  final List<Map<String, dynamic>> _effectsData = [
    {'name': 'Normal', 'icon': Icons.auto_awesome_outlined, 'color': Color(0xFF1877F2)},
    {'name': 'Beauty Glow', 'icon': Icons.face_retouching_natural, 'color': Color(0xFFE91E63)},
    {'name': 'Vintage', 'icon': Icons.filter_vintage, 'color': Color(0xFFD97706)},
    {'name': 'Neon', 'icon': Icons.bolt, 'color': Color(0xFF8B5CF6)},
    {'name': 'Warm Sun', 'icon': Icons.wb_sunny, 'color': Color(0xFFEA580C)},
    {'name': 'Cinema', 'icon': Icons.movie_filter, 'color': Color(0xFF0F766E)},
    {'name': 'Vivid', 'icon': Icons.palette, 'color': Color(0xFF16A34A)},
    {'name': 'B&W', 'icon': Icons.contrast, 'color': Color(0xFF374151)},
  ];

  final List<String> _stickersList = [
    '❤️', '🔥', '😎', '⭐', '🎉', '😍', '👑', '💯', '🎵', '✨', '🚀', '🥳', '💎', '🌸', '👏', '😂'
  ];

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode.toLowerCase();
    if (_mode == 'note') {
      _activeView = 'text_story';
    } else if (_mode == 'reel' || _mode == 'video' || _mode == 'camera') {
      _openLiveCamera();
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _videoController?.dispose();
    _audioPlayer.dispose();
    _textStoryController.dispose();
    _overlayTextController.dispose();
    _postCaptionController.dispose();
    _countdownTimer?.cancel();
    _recordDurationTimer?.cancel();
    super.dispose();
  }
  bool get _isUnlimitedMode =>
      _mode != 'reel' && _mode != 'story';

  Future<void> _openLiveCamera() async {
    setState(() => _activeView = 'camera');
    try {
      _cameras = await availableCameras();
      if (_cameras.isNotEmpty) {
        await _cameraController?.dispose();
        _cameraController = CameraController(
          _cameras[_selectedCameraIndex],
          ResolutionPreset.high,
          enableAudio: true,
        );
        await _cameraController!.initialize();
        if (mounted) setState(() => _isCameraReady = true);
      }
    } catch (_) {}
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isRecording) return;
    setState(() {
      _isCameraReady = false;
      _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    });
    await _openLiveCamera();
  }

  Future<void> _toggleFlash() async {
    if (_cameraController == null || !_isCameraReady) return;
    try {
      _isFlashOn = !_isFlashOn;
      await _cameraController!.setFlashMode(
        _isFlashOn ? FlashMode.torch : FlashMode.off,
      );
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _pickFromGallery({required bool isVideo}) async {
    final XFile? picked = isVideo
        ? await _picker.pickVideo(source: ImageSource.gallery)
        : await _picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (picked != null) {
      await _loadMediaIntoEditor(File(picked.path), isVideo: isVideo);
    }
  }

  Future<void> _openGalleryChoiceSheet() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_outlined, color: fbBlue),
              title: const Text('Select Photo from Gallery',
                  style: TextStyle(fontWeight: FontWeight.w600, color: fbText)),
              onTap: () {
                Navigator.pop(ctx);
                _pickFromGallery(isVideo: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined, color: fbBlue),
              title: const Text('Select Video from Gallery',
                  style: TextStyle(fontWeight: FontWeight.w600, color: fbText)),
              onTap: () {
                Navigator.pop(ctx);
                _pickFromGallery(isVideo: true);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadMediaIntoEditor(File file, {required bool isVideo}) async {
    await _videoController?.dispose();
    _videoController = null;
    _mediaFile = file;
    _isVideo = isVideo;
    _trimStart = 0.0;
    _trimEnd = 1.0;
    _brightness = 0.0;
    _activeEditTab = isVideo ? 'Trim' : 'Filters';
    if (isVideo) {
      _videoController = VideoPlayerController.file(file);
      await _videoController!.initialize();
      await _videoController!.setLooping(true);
      await _videoController!.play();
    }
    if (mounted) setState(() => _activeView = 'editor');
  }

  Future<void> _startCapture({required bool recordVideo}) async {
    if (_selectedTimer > 0 && !_isRecording) {
      setState(() => _countdownValue = _selectedTimer);
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) async {
        if (_countdownValue <= 1) {
          t.cancel();
          setState(() => _countdownValue = 0);
          await _runCapture(recordVideo: recordVideo);
        } else {
          setState(() => _countdownValue--);
        }
      });
    } else {
      await _runCapture(recordVideo: recordVideo);
    }
  }

  Future<void> _stopVideoAndOpenEditor() async {
    if (!_isRecording || _cameraController == null) return;
    _recordDurationTimer?.cancel();
    final video = await _cameraController!.stopVideoRecording();
    await _audioPlayer.stop();
    if (mounted) {
      setState(() {
        _isRecording = false;
        _isPaused = false;
        _recordingSeconds = 0;
      });
    }
    await _loadMediaIntoEditor(File(video.path), isVideo: true);
  }

  Future<void> _runCapture({required bool recordVideo}) async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
    if (!recordVideo) {
      final photo = await _cameraController!.takePicture();
      await _audioPlayer.stop();
      await _loadMediaIntoEditor(File(photo.path), isVideo: false);
    } else if (_isRecording) {
      if (_isPaused) {
        await _cameraController!.resumeVideoRecording();
        if (_selectedMusic != null && (_selectedMusic!['url'] ?? '').isNotEmpty) {
          await _audioPlayer.resume();
        }
        setState(() => _isPaused = false);
      } else {
        await _cameraController!.pauseVideoRecording();
        await _audioPlayer.pause();
        setState(() => _isPaused = true);
      }
    } else {
      await _cameraController!.startVideoRecording();
      if (_selectedMusic != null && (_selectedMusic!['url'] ?? '').isNotEmpty) {
        await _audioPlayer.play(UrlSource(_selectedMusic!['url']!));
      }
      setState(() {
        _isRecording = true;
        _isPaused = false;
        _recordingSeconds = 0;
      });
      _recordDurationTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (!_isPaused) {
          setState(() => _recordingSeconds++);
          if (!_isUnlimitedMode && _recordingSeconds >= _maxReelSeconds) {
            await _stopVideoAndOpenEditor();
          }
        }
      });
    }
  }
  void _openMusicSheet({bool isDark = true}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MusicPickerSheet(
        isDarkMode: isDark,
        onSelectMusic: (MusicTrackItem track) async {
          setState(() {
            _selectedMusic = {
              'title': track.title,
              'artist': track.artist,
              'url': track.audioUrl,
            };
          });
          if (track.audioUrl.isNotEmpty) {
            await _audioPlayer.stop();
            await _audioPlayer.play(UrlSource(track.audioUrl));
          }
        },
      ),
    );
  }

  Future<void> _handleExit() async {
    final hasWork = _mediaFile != null ||
        _textStoryController.text.trim().isNotEmpty ||
        _overlayText.isNotEmpty ||
        _selectedSticker.isNotEmpty;
    if (!hasWork) {
      await _audioPlayer.stop();
      if (mounted) Navigator.pop(context);
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('Discard or save changes?',
                  style: TextStyle(fontWeight: FontWeight.bold, color: fbText)),
            ),
            ListTile(
              leading: const Icon(Icons.bookmark_outline, color: fbBlue),
              title: const Text('Save as draft', style: TextStyle(color: fbText)),
              onTap: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString(
                  'nb_tok_active_draft',
                  jsonEncode({
                    'mode': _mode,
                    'text': _textStoryController.text,
                    'overlay': _overlayText,
                  }),
                );
                await _audioPlayer.stop();
                if (mounted) {
                  Navigator.pop(ctx);
                  Navigator.pop(context, 'draft_saved');
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Discard & Cancel',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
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
              title: const Text('Keep editing', style: TextStyle(color: fbBlue)),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  void _openPrivacySheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: ['Public', 'Followers', 'Only Me']
              .map(
                (p) => ListTile(
                  leading: Icon(
                    p == 'Only Me'
                        ? Icons.lock
                        : (p == 'Followers' ? Icons.group : Icons.public),
                    color: fbBlue,
                  ),
                  title: Text(p, style: const TextStyle(color: fbText)),
                  trailing: _selectedPrivacy == p
                      ? const Icon(Icons.check, color: fbBlue)
                      : null,
                  onTap: () {
                    setState(() => _selectedPrivacy = p);
                    Navigator.pop(ctx);
                  },
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  Future<void> _publish() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    final caption = _activeView == 'text_story'
        ? _textStoryController.text.trim()
        : (_postCaptionController.text.trim().isNotEmpty
            ? _postCaptionController.text.trim()
            : _overlayText.trim());
    if (_activeView != 'text_story' && _mediaFile == null) return;
    if (_activeView == 'text_story' && caption.isEmpty) return;

    setState(() => _isUploading = true);
    try {
      String? url;
      if (_mediaFile != null) {
        final ext = _mediaFile!.path.split('.').last;
        final name = '${user.id}_${DateTime.now().millisecondsSinceEpoch}.$ext';
        await _supabase.storage.from('post_images').upload(name, _mediaFile!);
        url = _supabase.storage.from('post_images').getPublicUrl(name);
      }
      if (_mode == 'story') {
        await _supabase.from('stories').insert({
          'user_id': user.id,
          'author_name': user.userMetadata?['full_name'] ?? user.email,
          'media_url': url ?? '',
          'media_type': _activeView == 'text_story'
              ? 'text'
              : (_isVideo ? 'video' : 'image'),
          'caption': caption,
          'bg_index': _bgGradientIndex,
          'sticker': _selectedSticker,
          'effect': _selectedEffect,
          'privacy': _selectedPrivacy,
          'music_title': _selectedMusic?['title'] ?? '',
          'music_url': _selectedMusic?['url'] ?? '',
        });
      } else {
        await _supabase.from('posts').insert({
          'user_id': user.id,
          'author_email': user.userMetadata?['full_name'] ?? user.email,
          'content': caption,
          'image_url': _isVideo ? null : url,
          'video_url': _isVideo ? url : null,
          'music_title': _selectedMusic?['title'],
          'music_url': _selectedMusic?['url'],
          'post_type': _mode,
          'privacy': _selectedPrivacy,
          'likes_count': 0,
        });
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('nb_tok_active_draft');
      await _audioPlayer.stop();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  ColorFilter _effectFilter() {
    switch (_selectedEffect) {
      case 'B&W':
        return const ColorFilter.matrix([
          0.33, 0.33, 0.33, 0, 0,
          0.33, 0.33, 0.33, 0, 0,
          0.33, 0.33, 0.33, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case 'Warm Sun':
        return const ColorFilter.mode(Color(0x33FF7E00), BlendMode.overlay);
      case 'Beauty Glow':
        return const ColorFilter.mode(Color(0x22FFC0CB), BlendMode.softLight);
      case 'Vintage':
        return const ColorFilter.mode(Color(0x33A16207), BlendMode.multiply);
      case 'Cinema':
        return const ColorFilter.mode(Color(0x260F766E), BlendMode.overlay);
      case 'Vivid':
        return const ColorFilter.mode(Color(0x26FF007F), BlendMode.softLight);
      case 'Neon':
        return const ColorFilter.mode(Color(0x2E00FFCC), BlendMode.difference);
      default:
        return const ColorFilter.mode(Colors.transparent, BlendMode.dst);
    }
  }

  ColorFilter _brightnessFilter() {
    final b = _brightness * 120;
    return ColorFilter.matrix([
      1, 0, 0, 0, b,
      0, 1, 0, 0, b,
      0, 0, 1, 0, b,
      0, 0, 0, 1, 0,
    ]);
  }
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleExit();
      },
      child: Scaffold(
        backgroundColor: fbWhite,
        body: SafeArea(
          child: _activeView == 'camera'
              ? _cameraUI()
              : _activeView == 'text_story'
                  ? _textStoryUI()
                  : _activeView == 'editor'
                      ? _editorUI()
                      : _activeView == 'post_page'
                          ? _postPageUI()
                          : _pickerUI(),
        ),
      ),
    );
  }

    Widget _pickerUI() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.close, color: fbText, size: 26),
                onPressed: _handleExit,
              ),
              Text(
                _mode == 'reel' ? 'Create reel' : 'Create story',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: fbText,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  setState(() => _activeView = 'text_story');
                  _openMusicSheet(isDark: false);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: fbBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.music_note_rounded, size: 16, color: fbBlue),
                      SizedBox(width: 4),
                      Text(
                        'Song',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: fbBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: _openPrivacySheet,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: fbBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.public, size: 15, color: fbBlue),
                      const SizedBox(width: 4),
                      Text(
                        '$_selectedPrivacy ▼',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: fbText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
        SizedBox(
          height: 140,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              _card(
                'Camera',
                Icons.camera_alt,
                [const Color(0xFF1877F2), const Color(0xFF00C6FF)],
                _openLiveCamera,
              ),
              _card(
                'Text',
                Icons.text_fields,
                [const Color(0xFFFF027B), const Color(0xFFE91E63)],
                () => setState(() => _activeView = 'text_story'),
              ),
              _card(
                'Music',
                Icons.music_note,
                [const Color(0xFFFF512F), const Color(0xFFF09819)],
                () {
                  setState(() => _activeView = 'text_story');
                  _openMusicSheet(isDark: false);
                },
              ),
              _card(
                'Boomerang',
                Icons.all_inclusive,
                [const Color(0xFF8E2DE2), const Color(0xFF4A00E0)],
                () {
                  setState(() {
                    _isVideoCaptureMode = true;
                    _maxReelSeconds = 3;
                  });
                  _openLiveCamera();
                },
              ),
              _card(
                'Poll',
                Icons.poll_outlined,
                [const Color(0xFF11998E), const Color(0xFF38EF7D)],
                () {
                  _textStoryController.text =
                      '📊 Ask a Question:\n\n✅ Yes   |   ❌ No';
                  setState(() => _activeView = 'text_story');
                },
              ),
              _card(
                'Templates',
                Icons.grid_view_rounded,
                [const Color(0xFFF7971E), const Color(0xFFFFD200)],
                _openTemplatesSheet,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Row(
            children: [
              const Text(
                'Gallery ▼',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: fbText,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => _pickFromGallery(isVideo: false),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: fbBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.photo_outlined, size: 16, color: fbBlue),
                      SizedBox(width: 4),
                      Text(
                        'Photo',
                        style: TextStyle(
                          color: fbBlue,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _pickFromGallery(isVideo: true),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: fbBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.videocam_outlined, size: 16, color: fbText),
                      SizedBox(width: 4),
                      Text(
                        'Video',
                        style: TextStyle(
                          color: fbText,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              GridView.count(
                crossAxisCount: 2,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.3,
                children: [
                  _quickTile(
                    'Select Photo',
                    'Edit with stickers & text',
                    Icons.photo_library_rounded,
                    fbBlue,
                    () => _pickFromGallery(isVideo: false),
                  ),
                  _quickTile(
                    'Select Video',
                    'Trim, filters & music',
                    Icons.video_library_rounded,
                    const Color(0xFFE91E63),
                    () => _pickFromGallery(isVideo: true),
                  ),
                  _quickTile(
                    'Selfie Camera',
                    'Front camera instant',
                    Icons.face_retouching_natural,
                    const Color(0xFF8E2DE2),
                    () {
                      _selectedCameraIndex = 1;
                      _openLiveCamera();
                    },
                  ),
                  _quickTile(
                    'Saved Draft',
                    'Continue your story',
                    Icons.bookmark_added_rounded,
                    const Color(0xFF11998E),
                    () async {
                      final prefs = await SharedPreferences.getInstance();
                      final raw = prefs.getString('nb_tok_active_draft');
                      if (raw != null) {
                        final data = jsonDecode(raw);
                        _textStoryController.text = data['text'] ?? '';
                        setState(() => _activeView = 'text_story');
                      } else if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('No saved draft found')),
                        );
                      }
                    },
                  ),
                ],
              ),
              Positioned(
                right: 18,
                bottom: 18,
                child: FloatingActionButton(
                  backgroundColor: fbBlue,
                  onPressed: _openLiveCamera,
                  child: const Icon(Icons.camera_alt, color: fbWhite),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _quickTile(
    String title,
    String subtitle,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: fbBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: color.withOpacity(0.15),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: fbText,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }

      void _openTemplatesSheet() {
    final List<Map<String, dynamic>> templates = List<Map<String, dynamic>>.of({
      {'title': '🎂 Happy Birthday', 'text': '🎂 Happy Birthday! 🎉', 'sticker': '🎂', 'effect': 'Beauty Glow', 'bg': 1},
      {'title': '☀️ Good Morning', 'text': '☀️ Good Morning ✨', 'sticker': '🌸', 'effect': 'Warm Sun', 'bg': 4},
      {'title': '🔥 New Vibe', 'text': '🔥 New Vibe Alert! 👇', 'sticker': '🔥', 'effect': 'Vivid', 'bg': 0},
      {'title': '✈️ Travel Diary', 'text': '✈️ Exploring the World 🌍', 'sticker': '🚀', 'effect': 'Cinema', 'bg': 3},
      {'title': '💜 Love & Quotes', 'text': '💜 Keep Shining Always ✨', 'sticker': '❤️', 'effect': 'Vintage', 'bg': 2},
    }.toList());

    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text('Choose a Story Template', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: fbText)),
            ),
            ...templates.map(
              (t) => ListTile(
                leading: CircleAvatar(backgroundColor: fbBlue.withOpacity(0.12), child: Text(t['sticker'], style: const TextStyle(fontSize: 20))),
                title: Text(t['title'], style: const TextStyle(fontWeight: FontWeight.bold, color: fbText)),
                subtitle: Text(t['text'], maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () {
                  Navigator.pop(ctx);
                  _applyTemplateWithMediaChoice(t);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _applyTemplateWithMediaChoice(Map<String, dynamic> t) {
    setState(() {
      _overlayText = t['text'] as String;
      _selectedSticker = t['sticker'] as String;
      _selectedEffect = t['effect'] as String;
      _bgGradientIndex = t['bg'] as int;
    });

    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text('Use "${t['title']}" with:', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: fbText)),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: fbBlue),
              title: const Text('Add My Photo', style: TextStyle(fontWeight: FontWeight.w600, color: fbText)),
              onTap: () {
                Navigator.pop(ctx);
                _pickFromGallery(isVideo: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.video_library_rounded, color: Color(0xFFE91E63)),
              title: const Text('Add My Video', style: TextStyle(fontWeight: FontWeight.w600, color: fbText)),
              onTap: () {
                Navigator.pop(ctx);
                _pickFromGallery(isVideo: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.text_fields_rounded, color: Color(0xFF11998E)),
              title: const Text('Text Card Only', style: TextStyle(fontWeight: FontWeight.w600, color: fbText)),
              onTap: () {
                Navigator.pop(ctx);
                setState(() {
                  _textStoryController.text = t['text'] as String;
                  _activeView = 'text_story';
                });
              },
            ),
          ],
        ),
      ),
    );
  }
      

  Widget _card(String title, IconData icon, List<Color> colors, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 105,
        margin: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              backgroundColor: fbWhite,
              child: Icon(icon, color: colors.first),
            ),
            const SizedBox(height: 10),
            Text(title,
                style: const TextStyle(color: fbWhite, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _textStoryUI() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: _storyGradients[_bgGradientIndex]),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.close, color: fbWhite, size: 28),
                onPressed: _handleExit,
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.music_note, color: fbWhite),
                onPressed: () => _openMusicSheet(isDark: true),
              ),
              IconButton(
                icon: const Icon(Icons.palette, color: fbWhite),
                onPressed: () => setState(() =>
                    _bgGradientIndex = (_bgGradientIndex + 1) % _storyGradients.length),
              ),
            ],
          ),
          if (_selectedMusic != null)
            Chip(label: Text(_selectedMusic!['title']!)),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: TextField(
                  controller: _textStoryController,
                  maxLines: null,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: fbWhite, fontSize: 26, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    hintText: 'Write your story or note...',
                    hintStyle: TextStyle(color: Colors.white70),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
          ),
          _shareBar(),
        ],
      ),
    );
  }
  Widget _cameraUI() {
    final double recordProgress = (!_isUnlimitedMode && _maxReelSeconds > 0)
        ? (_recordingSeconds / _maxReelSeconds).clamp(0.0, 1.0)
        : 0.0;
    final List<int> reelDurationOptions = List<int>.of({15, 30, 40}.toList());

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_isCameraReady && _cameraController != null)
          SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _cameraController!.value.previewSize?.height ?? 720,
                height: _cameraController!.value.previewSize?.width ?? 1280,
                child: ColorFiltered(
                  colorFilter: _effectFilter(),
                  child: CameraPreview(_cameraController!),
                ),
              ),
            ),
          )
        else
          const Center(child: CircularProgressIndicator(color: fbBlue)),
        if (!_isUnlimitedMode)
          Positioned(
            top: 4,
            left: 10,
            right: 10,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: _isRecording ? recordProgress : 0.0,
                backgroundColor: Colors.white38,
                valueColor: const AlwaysStoppedAnimation<Color>(fbBlue),
                minHeight: 4,
              ),
            ),
          ),
        Positioned(
          top: 16,
          left: 12,
          right: 12,
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.black45,
                child: IconButton(
                  icon: const Icon(Icons.close, color: fbWhite, size: 22),
                  onPressed: _handleExit,
                ),
              ),
              const Spacer(),
              if (_isRecording)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_isPaused ? Icons.pause : Icons.fiber_manual_record,
                          color: fbWhite, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        _isUnlimitedMode
                            ? '00:${_recordingSeconds.toString().padLeft(2, '0')}'
                            : '00:${_recordingSeconds.toString().padLeft(2, '0')} / 00:${_maxReelSeconds.toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          color: fbWhite,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                )
              else
                GestureDetector(
                  onTap: () => _openMusicSheet(isDark: false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: fbWhite,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.music_note, color: fbBlue, size: 18),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 140),
                          child: Text(
                            _selectedMusic?['title'] ?? 'Add Sound',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: fbText,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const Spacer(),
              Column(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.black45,
                    child: IconButton(
                      icon: const Icon(Icons.flip_camera_ios, color: fbWhite, size: 22),
                      onPressed: _switchCamera,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CircleAvatar(
                    backgroundColor: Colors.black45,
                    child: IconButton(
                      icon: Icon(
                        _isFlashOn ? Icons.flash_on : Icons.flash_off,
                        color: _isFlashOn ? Colors.amber : fbWhite,
                        size: 22,
                      ),
                      onPressed: _toggleFlash,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CircleAvatar(
                    backgroundColor: Colors.black45,
                    child: IconButton(
                      icon: Text(
                        _selectedTimer == 0 ? '3s' : '${_selectedTimer}s',
                        style: TextStyle(
                          color: _selectedTimer > 0 ? Colors.amber : fbWhite,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          if (_selectedTimer == 0) {
                            _selectedTimer = 3;
                          } else if (_selectedTimer == 3) {
                            _selectedTimer = 10;
                          } else {
                            _selectedTimer = 0;
                          }
                        });
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_countdownValue > 0)
          Center(
            child: Text(
              '$_countdownValue',
              style: const TextStyle(
                color: fbWhite,
                fontSize: 80,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_isRecording)
                SizedBox(
                  height: 76,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _effectsData.length,
                    itemBuilder: (ctx, i) {
                      final item = _effectsData[i];
                      final isSel = _selectedEffect == item['name'];
                      return GestureDetector(
                        onTap: () => setState(() => _selectedEffect = item['name']),
                        child: Container(
                          width: 66,
                          margin: const EdgeInsets.only(right: 8),
                          child: Column(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: fbWhite,
                                  border: Border.all(
                                    color: isSel ? fbBlue : Colors.white70,
                                    width: isSel ? 3 : 1.5,
                                  ),
                                ),
                                child: Icon(
                                  item['icon'] as IconData,
                                  color: item['color'] as Color,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item['name'],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: fbWhite,
                                  fontSize: 10,
                                  fontWeight:
                                      isSel ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  if (!_isRecording)
                    GestureDetector(
                      onTap: _openGalleryChoiceSheet,
                      child: Column(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: fbWhite, width: 1.5),
                            ),
                            child: const Icon(Icons.photo_library,
                                color: fbWhite, size: 22),
                          ),
                          const SizedBox(height: 3),
                          const Text('Gallery',
                              style: TextStyle(color: fbWhite, fontSize: 11)),
                        ],
                      ),
                    )
                  else
                    const SizedBox(width: 48),
                  GestureDetector(
                    onTap: () =>
                        _startCapture(recordVideo: _isVideoCaptureMode),
                    child: Container(
                      width: 74,
                      height: 74,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: fbWhite, width: 4),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _isVideoCaptureMode ? Colors.red : fbWhite,
                          shape: BoxShape.circle,
                        ),
                        child: _isRecording
                            ? Icon(
                                _isPaused ? Icons.play_arrow : Icons.pause,
                                color: fbWhite,
                                size: 34,
                              )
                            : null,
                      ),
                    ),
                  ),
                  if (_isRecording)
                    GestureDetector(
                      onTap: _stopVideoAndOpenEditor,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          color: fbBlue,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check,
                            color: fbWhite, size: 28),
                      ),
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                color: fbWhite,
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onTap: () {
                            if (!_isRecording) {
                              setState(() => _isVideoCaptureMode = false);
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'PHOTO',
                              style: TextStyle(
                                color: !_isVideoCaptureMode ? fbBlue : Colors.grey,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            if (!_isRecording) {
                              setState(() => _isVideoCaptureMode = true);
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'VIDEO',
                              style: TextStyle(
                                color: _isVideoCaptureMode ? fbBlue : Colors.grey,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_isVideoCaptureMode && !_isRecording && !_isUnlimitedMode)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: reelDurationOptions.map((sec) {
                            final isSel = _maxReelSeconds == sec;
                            return GestureDetector(
                              onTap: () => setState(() => _maxReelSeconds = sec),
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 6),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isSel ? fbBlue : fbBg,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  '${sec}s',
                                  style: TextStyle(
                                    color: isSel ? fbWhite : fbText,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
  TextStyle _getStyledOverlayText() {
    FontWeight weight = FontWeight.bold;
    FontStyle style = FontStyle.normal;
    double spacing = 0.0;
    List<Shadow>? shadows;
    if (_textFontStyle == 'Classic') {
      weight = FontWeight.w500;
    } else if (_textFontStyle == 'Italic') {
      style = FontStyle.italic;
    } else if (_textFontStyle == 'Neon') {
      spacing = 1.5;
      shadows = [
        Shadow(color: _overlayTextColor, blurRadius: 12),
        Shadow(color: _overlayTextColor, blurRadius: 24),
      ];
    }
    return TextStyle(
      color: _overlayTextColor,
      fontSize: _overlayTextSize,
      fontWeight: weight,
      fontStyle: style,
      letterSpacing: spacing,
      shadows: shadows,
    );
  }

  Widget _editorUI() {
    return Column(
      children: [
        Container(
          color: fbWhite,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, color: fbText, size: 20),
                onPressed: _handleExit,
              ),
              const Expanded(
                child: Center(
                  child: Text(
                    'Edit Media',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: fbText,
                    ),
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: fbBlue,
                  foregroundColor: fbWhite,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () {
                  setState(() {
                    _isTypingOnScreen = false;
                    _activeView = 'post_page';
                  });
                },
                child: const Text(
                  'Next',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            color: fbBg,
            padding: const EdgeInsets.all(14),
            child: Center(
              child: AspectRatio(
                aspectRatio: _isSquareCrop ? 1.0 : 9 / 16,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColorFiltered(
                        colorFilter: _brightnessFilter(),
                        child: ColorFiltered(
                          colorFilter: _effectFilter(),
                          child: _isVideo &&
                                  _videoController != null &&
                                  _videoController!.value.isInitialized
                              ? GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _videoController!.value.isPlaying
                                          ? _videoController!.pause()
                                          : _videoController!.play();
                                    });
                                  },
                                  child: VideoPlayer(_videoController!),
                                )
                              : (_mediaFile != null
                                  ? Image.file(_mediaFile!, fit: BoxFit.cover)
                                  : const SizedBox()),
                        ),
                      ),
                      if (_selectedMusic != null)
                        Positioned(
                          top: 12,
                          left: 12,
                          child: GestureDetector(
                            onTap: () => _openMusicSheet(isDark: false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.music_note,
                                      color: fbWhite, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    _selectedMusic!['title'] ?? '',
                                    style: const TextStyle(
                                        color: fbWhite, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (_isTypingOnScreen)
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: TextField(
                              controller: _overlayTextController,
                              autofocus: true,
                              maxLines: null,
                              textAlign: TextAlign.center,
                              style: _getStyledOverlayText(),
                              decoration: const InputDecoration(
                                hintText: 'Type text here...',
                                hintStyle: TextStyle(color: Colors.white70),
                                border: InputBorder.none,
                              ),
                              onChanged: (val) =>
                                  setState(() => _overlayText = val),
                              onSubmitted: (_) =>
                                  setState(() => _isTypingOnScreen = false),
                            ),
                          ),
                        ),
                      if (!_isTypingOnScreen && _overlayText.isNotEmpty)
                        Positioned(
                          left: _textOffset.dx,
                          top: _textOffset.dy,
                          child: GestureDetector(
                            onPanUpdate: (d) =>
                                setState(() => _textOffset += d.delta),
                            onTap: () {
                              _overlayTextController.text = _overlayText;
                              setState(() {
                                _activeEditTab = 'Text';
                                _isTypingOnScreen = true;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: _textBgMode == 0
                                    ? Colors.transparent
                                    : (_textBgMode == 1
                                        ? Colors.black54
                                        : fbWhite.withOpacity(0.85)),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                _overlayText,
                                style: _getStyledOverlayText(),
                              ),
                            ),
                          ),
                        ),
                      if (_selectedSticker.isNotEmpty)
                        Positioned(
                          left: _stickerOffset.dx,
                          top: _stickerOffset.dy,
                          child: GestureDetector(
                            onPanUpdate: (d) =>
                                setState(() => _stickerOffset += d.delta),
                            onLongPress: () =>
                                setState(() => _selectedSticker = ''),
                            child: Text(
                              _selectedSticker,
                              style: TextStyle(fontSize: 46 * _stickerScale),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Container(
          color: fbWhite,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _activeToolControl(),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  if (_isVideo) _editTabBtn('Trim', Icons.content_cut),
                  _editTabBtn('Filters', Icons.auto_awesome),
                  _editTabBtn('Stickers', Icons.star_border),
                  _editTabBtn('Text', Icons.title),
                  _editTabBtn('Adjust', Icons.tune),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
  Widget _activeToolControl() {
    if (_activeEditTab == 'Trim' && _isVideo) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Trim Video',
                  style: TextStyle(fontWeight: FontWeight.bold, color: fbText)),
              TextButton.icon(
                onPressed: () => _openMusicSheet(isDark: false),
                icon: const Icon(Icons.music_note, size: 16, color: fbBlue),
                label: const Text('Change Sound',
                    style: TextStyle(color: fbBlue, fontSize: 12)),
              ),
            ],
          ),
          RangeSlider(
            values: RangeValues(_trimStart, _trimEnd),
            activeColor: fbBlue,
            inactiveColor: fbBg,
            onChanged: (RangeValues vals) {
              setState(() {
                _trimStart = vals.start;
                _trimEnd = vals.end;
              });
              if (_videoController != null &&
                  _videoController!.value.isInitialized) {
                final total = _videoController!.value.duration;
                _videoController!.seekTo(total * _trimStart);
              }
            },
          ),
        ],
      );
    }
    if (_activeEditTab == 'Stickers') {
      return SizedBox(
        height: 52,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: _stickersList.length,
          itemBuilder: (ctx, i) {
            final emoji = _stickersList[i];
            return GestureDetector(
              onTap: () => setState(() => _selectedSticker = emoji),
              child: Container(
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: fbBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 26)),
              ),
            );
          },
        ),
      );
    }
    if (_activeEditTab == 'Filters') {
      return SizedBox(
        height: 62,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: _effectsData.length,
          itemBuilder: (ctx, i) {
            final item = _effectsData[i];
            final isSel = _selectedEffect == item['name'];
            return GestureDetector(
              onTap: () => setState(() => _selectedEffect = item['name']),
              child: Container(
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isSel ? fbBlue : fbBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(item['icon'] as IconData,
                        size: 18, color: isSel ? fbWhite : item['color'] as Color),
                    const SizedBox(width: 6),
                    Text(
                      item['name'],
                      style: TextStyle(
                        color: isSel ? fbWhite : fbText,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }
    if (_activeEditTab == 'Text') {
      final List<String> fonts = List<String>.of({'Modern', 'Classic', 'Italic', 'Neon'}.toList());
      final List<Color> textColors = List<Color>.of({
        Colors.white,
        Colors.black,
        Colors.redAccent,
        Colors.amber,
        const Color(0xFF1877F2),
        Colors.green,
        Colors.pinkAccent,
      }.toList());
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ...fonts.map((f) {
                final isSel = _textFontStyle == f;
                return GestureDetector(
                  onTap: () => setState(() => _textFontStyle = f),
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isSel ? fbBlue : fbBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      f,
                      style: TextStyle(
                        color: isSel ? fbWhite : fbText,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                );
              }),
              const Spacer(),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(Icons.format_color_fill, color: fbBlue, size: 20),
                onPressed: () => setState(() => _textBgMode = (_textBgMode + 1) % 3),
              ),
              const SizedBox(width: 10),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(
                  _isTypingOnScreen ? Icons.check_circle : Icons.keyboard,
                  color: fbBlue,
                  size: 22,
                ),
                onPressed: () {
                  _overlayTextController.text = _overlayText;
                  setState(() => _isTypingOnScreen = !_isTypingOnScreen);
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              ...textColors.map((c) {
                final isSel = _overlayTextColor == c;
                return GestureDetector(
                  onTap: () => setState(() => _overlayTextColor = c),
                  child: Container(
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSel ? fbBlue : Colors.grey.shade400,
                        width: isSel ? 2.5 : 1,
                      ),
                    ),
                  ),
                );
              }),
              Expanded(
                child: Slider(
                  value: _overlayTextSize,
                  min: 14,
                  max: 42,
                  activeColor: fbBlue,
                  onChanged: (v) => setState(() => _overlayTextSize = v),
                ),
              ),
            ],
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Brightness',
                style: TextStyle(fontWeight: FontWeight.bold, color: fbText)),
            TextButton.icon(
              onPressed: () => setState(() => _isSquareCrop = !_isSquareCrop),
              icon: const Icon(Icons.crop, size: 16, color: fbBlue),
              label: Text(_isSquareCrop ? '1:1 Square' : '9:16 Full',
                  style: const TextStyle(color: fbBlue, fontSize: 12)),
            ),
          ],
        ),
        Slider(
          value: _brightness,
          min: -0.5,
          max: 0.5,
          activeColor: fbBlue,
          inactiveColor: fbBg,
          onChanged: (v) => setState(() => _brightness = v),
        ),
      ],
    );
  }
  Widget _editTabBtn(String label, IconData icon) {
    final bool isSel = _activeEditTab == label;
    return GestureDetector(
      onTap: () {
        setState(() {
          _activeEditTab = label;
          if (label == 'Text') {
            _overlayTextController.text = _overlayText;
            _isTypingOnScreen = true;
          } else {
            _isTypingOnScreen = false;
          }
        });
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: isSel ? fbBlue : fbText, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: isSel ? fbBlue : fbText,
              fontSize: 11,
              fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _postPageUI() {
    final user = _supabase.auth.currentUser;
    final authorName = user?.userMetadata?['full_name'] ?? user?.email ?? 'NB Tok Creator';
    return Column(
      children: [
        Container(
          color: fbWhite,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, color: fbText, size: 20),
                onPressed: () => setState(() => _activeView = 'editor'),
              ),
              const Expanded(
                child: Text(
                  'Create Post',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: fbText,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: fbBlue,
                  foregroundColor: fbWhite,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: _isUploading ? null : _publish,
                child: _isUploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          color: fbWhite,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Post',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 22,
                      backgroundColor: fbBlue,
                      child: Icon(Icons.person, color: fbWhite),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            authorName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: fbText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          GestureDetector(
                            onTap: _openPrivacySheet,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: fbBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _selectedPrivacy == 'Only Me'
                                        ? Icons.lock
                                        : (_selectedPrivacy == 'Followers'
                                            ? Icons.group
                                            : Icons.public),
                                    size: 14,
                                    color: fbBlue,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$_selectedPrivacy ▼',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: fbText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _postCaptionController,
                        maxLines: 5,
                        style: const TextStyle(fontSize: 16, color: fbText),
                        decoration: const InputDecoration(
                          hintText:
                              'Write a caption, #hashtags, or @mention friends...',
                          hintStyle: TextStyle(color: Colors.grey),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 96,
                        height: 128,
                        color: Colors.black,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ColorFiltered(
                              colorFilter: _brightnessFilter(),
                              child: ColorFiltered(
                                colorFilter: _effectFilter(),
                                child: _isVideo &&
                                        _videoController != null &&
                                        _videoController!.value.isInitialized
                                    ? VideoPlayer(_videoController!)
                                    : (_mediaFile != null
                                        ? Image.file(_mediaFile!, fit: BoxFit.cover)
                                        : const SizedBox()),
                              ),
                            ),
                            if (_isVideo)
                              const Center(
                                child: Icon(Icons.play_circle_fill,
                                    color: fbWhite, size: 32),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      backgroundColor: fbBg,
                      avatar: const Icon(Icons.alternate_email,
                          size: 16, color: fbBlue),
                      label: const Text('Mention Friends',
                          style: TextStyle(color: fbText, fontSize: 12)),
                      onPressed: () {
                        _postCaptionController.text =
                            '${_postCaptionController.text} @';
                        _postCaptionController.selection =
                            TextSelection.fromPosition(
                          TextPosition(
                              offset: _postCaptionController.text.length),
                        );
                      },
                    ),
                    ActionChip(
                      backgroundColor: fbBg,
                      avatar: const Icon(Icons.tag, size: 16, color: fbBlue),
                      label: const Text('#Trending',
                          style: TextStyle(color: fbText, fontSize: 12)),
                      onPressed: () {
                        _postCaptionController.text =
                            '${_postCaptionController.text} #NBTok ';
                      },
                    ),
                    ActionChip(
                      backgroundColor: fbBg,
                      avatar: const Icon(Icons.music_note,
                          size: 16, color: fbBlue),
                      label: Text(
                        _selectedMusic?['title'] ?? 'Add Sound',
                        style: const TextStyle(color: fbText, fontSize: 12),
                      ),
                      onPressed: () => _openMusicSheet(isDark: false),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _shareBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      color: Colors.black38,
      child: Row(
        children: [
          TextButton.icon(
            onPressed: _openPrivacySheet,
            icon: const Icon(Icons.public, color: fbWhite),
            label: Text(_selectedPrivacy,
                style: const TextStyle(color: fbWhite)),
          ),
          const Spacer(),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: fbBlue,
              foregroundColor: fbWhite,
            ),
            onPressed: _isUploading ? null : _publish,
            child: _isUploading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: fbWhite,
                      strokeWidth: 2,
                    ),
                  )
                : const Text('Share now'),
          ),
        ],
      ),
    );
  }
}
