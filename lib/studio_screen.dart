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
  bool _isFlashOn = false;

  // Countdown & Reel Max Duration (15s, 30s, 60s)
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
  Offset _textOffset = const Offset(70, 240);
  String _selectedSticker = '';
  Offset _stickerOffset = const Offset(140, 320);
  final String _mentionUser = '';
  bool _isSquareCrop = false;
  bool _isUploading = false;

  final List<String> _effectsList = [
    'Normal',
    '8K UltraHD',
    'Warm Sunset',
    'Glitch',
    'B&W',
    'Vivid',
  ];
  final List<String> _stickersList = [
    '❤️', '🔥', '😂', '😍', '🎉', '✨', '👑', '💎', '🇳🇵', '🌍', '🎵', '💯',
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
    _countdownTimer?.cancel();
    _recordDurationTimer?.cancel();
    super.dispose();
  }

  Future<void> _openLiveCamera() async {
    setState(() => _activeView = 'camera');
    try {
      _cameras = await availableCameras();
      if (_cameras.isNotEmpty) {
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

  Future<void> _pickFromGallery({required bool isVideo}) async {
    final XFile? picked = isVideo
        ? await _picker.pickVideo(source: ImageSource.gallery)
        : await _picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (picked != null) {
      await _loadMediaIntoEditor(File(picked.path), isVideo: isVideo);
    }
  }

  Future<void> _loadMediaIntoEditor(File file, {required bool isVideo}) async {
    await _videoController?.dispose();
    _videoController = null;
    _mediaFile = file;
    _isVideo = isVideo;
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
      await _stopVideoAndOpenEditor();
    } else {
      await _cameraController!.startVideoRecording();
      if (_selectedMusic != null && (_selectedMusic!['url'] ?? '').isNotEmpty) {
        await _audioPlayer.play(UrlSource(_selectedMusic!['url']!));
      }
      setState(() {
        _isRecording = true;
        _recordingSeconds = 0;
      });
      _recordDurationTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() => _recordingSeconds++);
        if (_recordingSeconds >= _maxReelSeconds) {
          await _stopVideoAndOpenEditor();
        }
      });
    }
  }

  // ग्लोबल म्युजिक पिकर (music_picker_sheet.dart) खोल्ने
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
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text(
              'Want to finish this later?',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.bookmark_outline),
            title: const Text('Save as draft'),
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
            title: const Text('Discard', style: TextStyle(color: Colors.red)),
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
            title: const Text('Continue', style: TextStyle(color: fbBlue)),
            onTap: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }
  void _openPrivacySheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: fbWhite,
      builder: (ctx) => Column(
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
                title: Text(p),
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
    );
  }

  Future<void> _publish() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    final caption = _activeView == 'text_story'
        ? _textStoryController.text.trim()
        : _overlayText.trim();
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
          'mention': _mentionUser,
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
      case 'Warm Sunset':
        return const ColorFilter.mode(Color(0x33FF7E00), BlendMode.overlay);
      case '8K UltraHD':
        return const ColorFilter.mode(Color(0x1A00B4FF), BlendMode.hardLight);
      case 'Vivid':
        return const ColorFilter.mode(Color(0x26FF007F), BlendMode.softLight);
      case 'Glitch':
        return const ColorFilter.mode(Color(0x2E00FFCC), BlendMode.difference);
      default:
        return const ColorFilter.mode(Colors.transparent, BlendMode.dst);
    }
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
                      : _pickerUI(),
        ),
      ),
    );
  }

  Widget _pickerUI() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.close, color: fbText, size: 28),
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
            IconButton(
              icon: const Icon(Icons.settings_outlined, color: fbText),
              onPressed: _openPrivacySheet,
            ),
          ],
        ),
        SizedBox(
          height: 145,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              _card(
                'Text',
                Icons.text_fields,
                [const Color(0xFF9C27B0), const Color(0xFFE91E63)],
                () => setState(() => _activeView = 'text_story'),
              ),
              _card(
                'Music',
                Icons.music_note,
                [const Color(0xFFFF5722), const Color(0xFFFF9800)],
                () {
                  setState(() => _activeView = 'text_story');
                  _openMusicSheet(isDark: false);
                },
              ),
              _card(
                'Camera',
                Icons.camera_alt,
                [const Color(0xFF1877F2), const Color(0xFF00B4DB)],
                _openLiveCamera,
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Gallery ▼',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: fbText,
            ),
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: fbBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              children: [
                Center(
                  child: Wrap(
                    spacing: 12,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: fbBlue,
                          foregroundColor: fbWhite,
                        ),
                        onPressed: () => _pickFromGallery(isVideo: false),
                        icon: const Icon(Icons.image),
                        label: const Text('Photo'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pickFromGallery(isVideo: true),
                        icon: const Icon(Icons.videocam),
                        label: const Text('Video'),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: FloatingActionButton(
                    backgroundColor: fbBlue,
                    onPressed: _openLiveCamera,
                    child: const Icon(Icons.camera_alt, color: fbWhite),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _card(
    String title,
    IconData icon,
    List<Color> colors,
    VoidCallback onTap,
  ) {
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
            Text(
              title,
              style: const TextStyle(
                color: fbWhite,
                fontWeight: FontWeight.bold,
              ),
            ),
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
                onPressed: () => setState(
                  () => _bgGradientIndex =
                      (_bgGradientIndex + 1) % _storyGradients.length,
                ),
              ),
            ],
          ),
          if (_selectedMusic != null) Chip(label: Text(_selectedMusic!['title']!)),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: TextField(
                  controller: _textStoryController,
                  maxLines: null,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: fbWhite,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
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
    final double recordProgress = _maxReelSeconds > 0
        ? (_recordingSeconds / _maxReelSeconds).clamp(0.0, 1.0)
        : 0.0;

    final List<int> countdownOptions = List<int>.of(<int>[0, 3, 10, 15, 30]);
    final List<int> reelDurationOptions = List<int>.of(<int>[15, 30, 60]);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_isCameraReady && _cameraController != null)
          CameraPreview(_cameraController!)
        else
          const Center(child: CircularProgressIndicator()),

        Positioned(
          top: 4,
          left: 10,
          right: 10,
          child: LinearProgressIndicator(
            value: _isRecording ? recordProgress : 0.0,
            minHeight: 4,
            backgroundColor: Colors.white24,
            valueColor: const AlwaysStoppedAnimation(Colors.redAccent),
          ),
        ),

        if (_countdownValue > 0)
          Center(
            child: CircleAvatar(
              radius: 40,
              backgroundColor: Colors.black54,
              child: Text(
                '$_countdownValue',
                style: const TextStyle(fontSize: 36, color: fbWhite),
              ),
            ),
          ),

        Positioned(
          top: 16,
          left: 10,
          right: 10,
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.close, color: fbWhite),
                onPressed: _handleExit,
              ),
              const Spacer(),
              ActionChip(
                avatar: const Icon(Icons.music_note, size: 16, color: fbBlue),
                label: Text(_selectedMusic?['title'] ?? 'Add Music'),
                onPressed: () => _openMusicSheet(isDark: true),
              ),
              const Spacer(),
              IconButton(
                icon: Icon(
                  _isFlashOn ? Icons.flash_on : Icons.flash_off,
                  color: fbWhite,
                ),
                onPressed: () async {
                  _isFlashOn = !_isFlashOn;
                  await _cameraController?.setFlashMode(
                    _isFlashOn ? FlashMode.torch : FlashMode.off,
                  );
                  setState(() {});
                },
              ),
            ],
          ),
        ),

        Positioned(
          right: 12,
          top: 74,
          child: Column(
            children: [
              IconButton(
                icon: const Icon(Icons.flip_camera_ios, color: fbWhite),
                onPressed: () async {
                  if (_cameras.length < 2) return;
                  _selectedCameraIndex =
                      (_selectedCameraIndex + 1) % _cameras.length;
                  await _cameraController?.dispose();
                  await _openLiveCamera();
                },
              ),
              ActionChip(
                label: Text(_selectedTimer == 0 ? 'Timer' : '${_selectedTimer}s'),
                onPressed: () {
                  setState(
                    () => _selectedTimer = countdownOptions[
                        (countdownOptions.indexOf(_selectedTimer) + 1) %
                            countdownOptions.length],
                  );
                },
              ),
            ],
          ),
        ),

        Positioned(
          bottom: 20,
          left: 0,
          right: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isRecording)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '00:${_recordingSeconds.toString().padLeft(2, '0')} / 00:${_maxReelSeconds.toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      color: fbWhite,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),

              if (!_isRecording)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: reelDurationOptions.map((sec) {
                      final isSel = _maxReelSeconds == sec;
                      return GestureDetector(
                        onTap: () => setState(() => _maxReelSeconds = sec),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: isSel ? fbWhite : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            '${sec}s',
                            style: TextStyle(
                              color: isSel ? fbText : fbWhite,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.photo_library,
                      color: fbWhite,
                      size: 30,
                    ),
                    onPressed: () => _pickFromGallery(isVideo: false),
                  ),
                  GestureDetector(
                    onTap: () => _startCapture(recordVideo: false),
                    child: Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: fbWhite, width: 4),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _isRecording ? Icons.stop_circle : Icons.videocam,
                      color: _isRecording ? Colors.red : fbWhite,
                      size: 34,
                    ),
                    onPressed: () => _startCapture(recordVideo: true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _editorUI() {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColorFiltered(
          colorFilter: _effectFilter(),
          child: Center(
            child: AspectRatio(
              aspectRatio: _isSquareCrop ? 1.0 : 9 / 16,
              child: _isVideo && _videoController != null
                  ? VideoPlayer(_videoController!)
                  : Image.file(_mediaFile!, fit: BoxFit.cover),
            ),
          ),
        ),
        if (_overlayText.isNotEmpty)
          Positioned(
            left: _textOffset.dx,
            top: _textOffset.dy,
            child: GestureDetector(
              onPanUpdate: (d) => setState(() => _textOffset += d.delta),
              child: Container(
                padding: const EdgeInsets.all(8),
                color: Colors.black45,
                child: Text(
                  _overlayText,
                  style: const TextStyle(
                    color: fbWhite,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        if (_selectedSticker.isNotEmpty)
          Positioned(
            left: _stickerOffset.dx,
            top: _stickerOffset.dy,
            child: GestureDetector(
              onPanUpdate: (d) => setState(() => _stickerOffset += d.delta),
              child: Text(
                _selectedSticker,
                style: const TextStyle(fontSize: 50),
              ),
            ),
          ),
        Positioned(
          top: 10,
          left: 10,
          child: IconButton(
            icon: const Icon(Icons.close, color: fbWhite),
            onPressed: _handleExit,
          ),
        ),
        Positioned(
          right: 10,
          top: 50,
          child: Column(
            children: [
              IconButton(
                icon: const Icon(Icons.emoji_emotions, color: fbWhite),
                onPressed: () => showModalBottomSheet(
                  context: context,
                  builder: (ctx) => Wrap(
                    children: _stickersList
                        .map(
                          (s) => TextButton(
                            onPressed: () {
                              setState(() => _selectedSticker = s);
                              Navigator.pop(ctx);
                            },
                            child: Text(s, style: const TextStyle(fontSize: 30)),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.text_fields, color: fbWhite),
                onPressed: () {
                  final c = TextEditingController(text: _overlayText);
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      content: TextField(controller: c),
                      actions: [
                        TextButton(
                          onPressed: () {
                            setState(() => _overlayText = c.text);
                            Navigator.pop(ctx);
                          },
                          child: const Text('OK'),
                        ),
                      ],
                    ),
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.music_note, color: fbWhite),
                onPressed: () => _openMusicSheet(isDark: true),
              ),
              IconButton(
                icon: const Icon(Icons.auto_awesome, color: fbWhite),
                onPressed: () => showModalBottomSheet(
                  context: context,
                  builder: (ctx) => Wrap(
                    children: _effectsList
                        .map(
                          (e) => ChoiceChip(
                            label: Text(e),
                            selected: _selectedEffect == e,
                            onSelected: (bool val) {
                              setState(() => _selectedEffect = e);
                              Navigator.pop(ctx);
                            },
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.crop, color: fbWhite),
                onPressed: () => setState(() => _isSquareCrop = !_isSquareCrop),
              ),
            ],
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: _shareBar(),
        ),
      ],
    );
  }

  Widget _shareBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: Colors.black54,
      child: Row(
        children: [
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: fbWhite,
              side: const BorderSide(color: Colors.white54),
            ),
            onPressed: _openPrivacySheet,
            icon: const Icon(Icons.public, size: 18),
            label: Text(_selectedPrivacy),
          ),
          const Spacer(),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: fbBlue,
              foregroundColor: fbWhite,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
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
                : const Text(
                    'Share',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
          ),
        ],
      ),
    );
  }
}
