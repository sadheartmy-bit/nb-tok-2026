import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;

class MusicTrackItem {
  final String id;
  final String title;
  final String artist;
  final String duration;
  final String audioUrl;
  final String coverUrl;

  MusicTrackItem({
    required this.id,
    required this.title,
    required this.artist,
    required this.duration,
    required this.audioUrl,
    required this.coverUrl,
  });

  factory MusicTrackItem.fromItunesSearchJson(Map<String, dynamic> json) {
    final int millis = (json['trackTimeMillis'] ?? 30000) as int;
    final int totalSec = (millis / 1000).round().clamp(15, 30);
    final String formattedDur = '0:${totalSec.toString().padLeft(2, '0')}';

    return MusicTrackItem(
      id: (json['trackId'] ?? DateTime.now().millisecondsSinceEpoch).toString(),
      title: (json['trackName'] ?? 'Trending Track').toString(),
      artist: (json['artistName'] ?? 'Global Artist').toString(),
      duration: formattedDur,
      audioUrl: (json['previewUrl'] ?? '').toString(),
      coverUrl: (json['artworkUrl100'] ?? '')
          .toString()
          .replaceAll('100x100', '300x300'),
    );
  }
}

class MusicPickerSheet extends StatefulWidget {
  final Function(MusicTrackItem track) onSelectMusic;
  final bool isDarkMode;

  const MusicPickerSheet({
    super.key,
    required this.onSelectMusic,
    this.isDarkMode = true,
  });

  @override
  State<MusicPickerSheet> createState() => _MusicPickerSheetState();
}

class _MusicPickerSheetState extends State<MusicPickerSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final AudioPlayer _audioPlayer = AudioPlayer();
  Timer? _debounce;

  String? _playingTrackId;
  bool _isLoadingTrending = true;
  bool _isLoadingForYou = true;
  bool _isLoadingAudio = false;

  List<MusicTrackItem> _trendingTracks = [];
  List<MusicTrackItem> _forYouTracks = [];
  final Set<String> _savedIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_handleTabSwitch);

    // खुल्ने बित्तिकै Trending र For You दुवै अटोमेटिक लोड गर्ने
    _loadAutoTrendingSongs();
    _loadAutoForYouSongs();

    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() => _playingTrackId = null);
      }
    });
  }

  void _handleTabSwitch() {
    if (_tabController.indexIsChanging) return;
    if (_tabController.index == 0 && _trendingTracks.isEmpty) {
      _loadAutoTrendingSongs();
    } else if (_tabController.index == 1 && _forYouTracks.isEmpty) {
      _loadAutoForYouSongs();
    }
  }

  // १. Trending ट्याब: संसारभरि अहिले चलिरहेका भाइरल र टप चार्ट गीतहरू अटोमेटिक तान्ने
  Future<void> _loadAutoTrendingSongs() async {
    setState(() => _isLoadingTrending = true);
    try {
      final List<String> globalTrendingQueries = [
        'global top hits 2026',
        'viral tiktok trending music',
        'nepali trending viral song',
        'bollywood superhit trending',
      ];

      final List<MusicTrackItem> combined = [];
      final Set<String> seenIds = {};

      for (final q in globalTrendingQueries) {
        final items = await _fetchFromApi(q, limit: 10);
        for (final item in items) {
          if (!seenIds.contains(item.id)) {
            seenIds.add(item.id);
            combined.add(item);
          }
        }
      }

      if (mounted) {
        setState(() {
          _trendingTracks = combined;
          _isLoadingTrending = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingTrending = false);
    }
  }

  // २. For You ट्याब: मिक्स रोमान्टिक, रमाइलो र लोकप्रिय गीतहरू अटोमेटिक तान्ने
  Future<void> _loadAutoForYouSongs() async {
    setState(() => _isLoadingForYou = true);
    try {
      final List<String> forYouQueries = [
        'melody acoustic hits',
        'arijit singh top songs',
        'sushant kc sajjan raj vaidya',
        'funny comedy sound effects',
      ];

      final List<MusicTrackItem> combined = [];
      final Set<String> seenIds = {};

      for (final q in forYouQueries) {
        final items = await _fetchFromApi(q, limit: 8);
        for (final item in items) {
          if (!seenIds.contains(item.id)) {
            seenIds.add(item.id);
            combined.add(item);
          }
        }
      }

      if (mounted) {
        setState(() {
          _forYouTracks = combined;
          _isLoadingForYou = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingForYou = false);
    }
  }

  Future<List<MusicTrackItem>> _fetchFromApi(String query, {int limit = 25}) async {
        final uri = Uri.https(
              'itunes' '.apple' '.com',


      '/search',
      {
        'term': query,
        'media': 'music',
        'entity': 'song',
        'limit': '$limit',
      },
    );

    final response = await http.get(uri).timeout(const Duration(seconds: 10));
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final List results = (data['results'] ?? []) as List;
      return results
          .map((e) => MusicTrackItem.fromItunesSearchJson(e as Map<String, dynamic>))
          .where((t) => t.audioUrl.isNotEmpty)
          .toList();
    }
    return [];
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      final q = value.trim();
      if (q.isEmpty) {
        _loadAutoTrendingSongs();
        return;
      }
      setState(() => _isLoadingTrending = true);
      final results = await _fetchFromApi(q, limit: 30);
      if (mounted) {
        setState(() {
          _tabController.index = 0;
          _trendingTracks = results;
          _isLoadingTrending = false;
        });
      }
    });
  }

  Future<void> _togglePlayPreview(MusicTrackItem track) async {
    if (_playingTrackId == track.id) {
      await _audioPlayer.stop();
      setState(() => _playingTrackId = null);
      return;
    }

    setState(() {
      _isLoadingAudio = true;
      _playingTrackId = track.id;
    });

    try {
      await _audioPlayer.stop();
      await _audioPlayer.play(UrlSource(track.audioUrl));
    } catch (_) {
      if (mounted) setState(() => _playingTrackId = null);
    } finally {
      if (mounted) setState(() => _isLoadingAudio = false);
    }
  }

  void _toggleSaveTrack(MusicTrackItem track) {
    setState(() {
      if (_savedIds.contains(track.id)) {
        _savedIds.remove(track.id);
      } else {
        _savedIds.add(track.id);
        if (!_forYouTracks.any((t) => t.id == track.id)) {
          _forYouTracks.insert(0, track);
        }
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _audioPlayer.stop();
    _audioPlayer.dispose();
    _searchController.dispose();
    _tabController.removeListener(_handleTabSwitch);
    _tabController.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final bool dark = widget.isDarkMode;
    final Color bgColor = dark ? const Color(0xFF14161B) : Colors.white;
    final Color textColor = dark ? Colors.white : Colors.black87;
    final Color subTextColor = dark ? Colors.white60 : Colors.grey.shade600;
    final Color searchFill = dark ? const Color(0xFF22252E) : Colors.grey.shade100;
    final Color dividerColor = dark ? Colors.white12 : Colors.grey.shade200;

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: dark ? Colors.white24 : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 6),
            child: Row(
              children: [
                const Icon(Icons.music_note_rounded, color: Colors.blueAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Select Sound',
                    style: TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: subTextColor),
                  onPressed: () {
                    _audioPlayer.stop();
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: TextField(
              controller: _searchController,
              style: TextStyle(color: textColor, fontSize: 14),
              onChanged: (val) {
                setState(() {});
                _onSearchChanged(val);
              },
              decoration: InputDecoration(
                hintText: 'Search songs or artists...',
                hintStyle: TextStyle(color: subTextColor, fontSize: 13.5),
                prefixIcon: const Icon(Icons.search, color: Colors.blueAccent),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, size: 18, color: subTextColor),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                          _onSearchChanged('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: searchFill,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          TabBar(
            controller: _tabController,
            labelColor: Colors.blueAccent,
            unselectedLabelColor: subTextColor,
            indicatorColor: Colors.blueAccent,
            indicatorWeight: 2.5,
            onTap: (index) {
              if (index == 0) {
                if (_searchController.text.isNotEmpty) {
                  _searchController.clear();
                }
                _loadAutoTrendingSongs();
              } else if (index == 1 && _forYouTracks.isEmpty) {
                _loadAutoForYouSongs();
              }
            },
            tabs: const [
              Tab(text: 'Trending'),
              Tab(text: 'For You'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _isLoadingTrending
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.blueAccent),
                      )
                    : _buildTrackList(
                        _trendingTracks,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        dividerColor: dividerColor,
                      ),
                _isLoadingForYou
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.blueAccent),
                      )
                    : _buildTrackList(
                        _forYouTracks,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        dividerColor: dividerColor,
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackList(
    List<MusicTrackItem> tracks, {
    required Color textColor,
    required Color subTextColor,
    required Color dividerColor,
  }) {
    if (tracks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No songs available right now.',
            textAlign: TextAlign.center,
            style: TextStyle(color: subTextColor, fontSize: 14.5),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      itemCount: tracks.length,
      separatorBuilder: (_, __) => Divider(height: 1, color: dividerColor),
      itemBuilder: (context, index) {
        final track = tracks[index];
        final isPlaying = _playingTrackId == track.id;
        final isSaved = _savedIds.contains(track.id);

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          leading: GestureDetector(
            onTap: () => _togglePlayPreview(track),
            child: Stack(
              alignment: Alignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    track.coverUrl,
                    width: 54,
                    height: 54,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 54,
                      height: 54,
                      color: Colors.blueAccent.withValues(alpha: 0.15),
                      child: const Icon(Icons.music_note, color: Colors.blueAccent),
                    ),
                  ),
                ),
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: _isLoadingAudio && isPlaying
                      ? const Padding(
                          padding: EdgeInsets.all(15),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: isPlaying ? Colors.blueAccent : Colors.white,
                          size: 32,
                        ),
                ),
              ],
            ),
          ),
          title: Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14.5,
              color: isPlaying ? Colors.blueAccent : textColor,
            ),
          ),
          subtitle: Text(
            '${track.artist} • ${track.duration}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: subTextColor),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: Icon(
                  isSaved ? Icons.bookmark : Icons.bookmark_border,
                  color: isSaved ? Colors.amber : subTextColor,
                ),
                onPressed: () => _toggleSaveTrack(track),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                onPressed: () {
                  _audioPlayer.stop();
                  widget.onSelectMusic(track);
                  Navigator.pop(context);
                },
                child: const Text(
                  'Use',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
