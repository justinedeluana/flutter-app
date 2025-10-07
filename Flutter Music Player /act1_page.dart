import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'dart:math';


/// Main Activity Page for the Music Player
/// 
/// This is the entry point for the music player application featuring:
/// - Responsive design (desktop/mobile layouts)
/// - Synchronized lyrics with SRT file support
/// - Spotify-like shuffle and queue management
/// - Hero animations and smooth transitions
/// - Real-time audio playback with progress tracking
class ActivityPage1 extends StatefulWidget {
  const ActivityPage1({super.key});

  @override
  _MusicPlayerState createState() => _MusicPlayerState();
}

/// Data class for storing individual lyrics line information
/// 
/// Each lyrics line contains:
/// - startTime: When the lyric should start displaying
/// - endTime: When the lyric should stop being highlighted
/// - text: The actual lyric text content
/// 
/// Used for SRT subtitle parsing and synchronization
class LyricsLine {
  final Duration startTime;
  final Duration endTime;
  final String text;

  LyricsLine({
    required this.startTime,
    required this.endTime,
    required this.text,
  });
}

// Here's where all the magic happens - our main state class and variables

/// Main state class for the music player with responsive design support
/// 
/// Manages all aspects of the music player including:
/// - Audio playback and control
/// - UI state and navigation
/// - Lyrics synchronization
/// - Shuffle and queue management
/// - Responsive layout switching
/// - Animation controllers
class _MusicPlayerState extends State<ActivityPage1>
    with TickerProviderStateMixin {
    
  // First, let's set up our core audio and playback variables
  
  /// Main audio player instance for MP3 playback
  final AudioPlayer _audioPlayer = AudioPlayer();
  
  /// Current song index in the playlist (0-based)
  int _currentIndex = 0;
  
  /// Whether audio is currently playing (true) or paused/stopped (false)
  bool _isPlaying = false;
  
  /// UI state: true = player view, false = playlist view
  bool _isPlayerView = false;
  
  /// Total duration of current song
  Duration _duration = Duration.zero;
  
  /// Current playback position
  Duration _position = Duration.zero;
  
  // Now for the playback controls and modes (repeat, shuffle, etc.)
  
  /// Repeat mode: 0 = off, 1 = repeat all, 2 = repeat one
  int _repeatMode = 0;
  
  /// Whether shuffle mode is enabled
  bool _isShuffleOn = false;
  
  // Here's the cool part - our Spotify-like shuffle system!
  
  /// Persistent shuffled playlist order (not random each time)
  List<int> _shuffledPlaylist = [];
  
  /// Current position within the shuffled playlist
  int _shuffledIndex = 0;
  
  // UI state and queue management variables
  
  /// Whether the queue popup is currently visible
  bool _showQueue = false;
  
  // Animation controllers for smooth transitions and effects
  
  /// Controls page transition animations
  late final AnimationController _pageController;
  
  /// Controls lyrics panel slide animations
  late final AnimationController _lyricsController;
  
  /// Controls button press animations
  late final AnimationController _buttonAnimationController;
  

  // Our music collection and assets (kept simple with hard-coded values)
  
  /// Music library - MP3 files in assets/music/
  /// 
  /// Format: "Artist - Song Title.mp3"
  /// Add new songs here and ensure corresponding assets exist
  final List<String> songs = [
    "assets/music/Frank Sinatra - My Way.mp3",
    "assets/music/PREP - Who Got You Singing Again.mp3",
    "assets/music/PREP - Cheapest Flight.mp3",
    "assets/music/Ne-yo - So Sick.mp3",
    "assets/music/The Smashing Pumpkins - Tonight Tonight.mp3",
    "assets/music/Hale - The Day You Said Goodnight.mp3",
    "assets/music/PDL - Pauwi Nako",
    "assets/music/Earl Agustin - Tibok.mp3",
    "assets/music/Maki - Dilaw.mp3",
  ];

  /// Album cover images - corresponds to song indices
  /// 
  /// Format: cover[songIndex] = 'assets/cover/coverX.jpg'
  /// Falls back to background.jpg for missing covers
  /// Extended to prevent index out of bounds errors
  final List<String> cover = [
    'assets/cover/cover1.jpg',
    'assets/cover/cover2.jpg',
    'assets/cover/cover3.jpg',
    'assets/cover/cover4.jpg',
    'assets/cover/cover5.jpg',
    // Fallback images for safety (extends beyond song count)
    'assets/background.jpg',
    'assets/background.jpg',
    'assets/background.jpg',
    'assets/background.jpg',
    'assets/background.jpg',
    'assets/background.jpg',
    'assets/background.jpg',
    'assets/background.jpg',
    'assets/background.jpg',
    'assets/background.jpg',
    'assets/background.jpg',
  ];

  // The lyrics system for real-time synchronization
  
  /// Parsed SRT lyrics mapped by song index
  /// Key: song index, Value: list of LyricsLine objects
  final Map<int, List<LyricsLine>> _srtLyrics = {};
  
  /// Index of currently highlighted lyric line
  int _currentLyricsIndex = 0;
  
  /// Controls auto-scrolling of lyrics display
  final ScrollController _lyricsScrollController = ScrollController();
  
  /// Loading states for each song's lyrics (prevents multiple loads)
  final Map<int, bool> _lyricsLoadingStates = {};

  // Here are some helpful utility methods to make everything work smoothly
  
  /// Generate SRT file paths automatically based on song names
  /// 
  /// Takes a song file like "assets/music/Artist - Song.mp3"
  /// Returns "assets/lyrics/Artist - Song.srt"
  /// Ensures lyrics files match their corresponding audio files
  String _getSrtPath(int songIndex) {
    if (songIndex >= songs.length) return '';
    String filename = songs[songIndex].split("/").last.replaceAll('.mp3', '');
    return "assets/lyrics/$filename.srt";
  }

  // Let's initialize everything and set up our lifecycle methods
  
  @override
  void initState() {
    super.initState();
    
    // First, let's load our assets and get everything ready
    
    // Load all SRT lyrics files asynchronously
    _loadAllSrtFiles();
    
    // Now let's set up our animation controllers for smooth effects
    
    // Page transition animations (playlist ↔ player)
    _pageController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    
    // Lyrics panel slide animations
    _lyricsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    
    // Button press feedback animations
    _buttonAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
  
    // Time to set up our audio player event listeners for real-time updates

    // Listen for song duration changes (when new song loads)
    _audioPlayer.onDurationChanged.listen((d) {
      if (mounted) {
        setState(() => _duration = d);
      }
    });

    // Enhanced position listener for Spotify-like precision
    // Optimized for smooth lyrics sync and responsive UI updates
    _audioPlayer.onPositionChanged.listen((p) {
      if (mounted) {
        setState(() {
          _position = p;
        });
        
        // Spotify-like lyrics sync with optimized frequency
        // Only update lyrics when actually needed to reduce jank
        _updateCurrentLyricsIndex();
      }
    });

    // Handle song completion (auto-advance, repeat modes)
    _audioPlayer.onPlayerComplete.listen((event) {
      _handleSongComplete();
    });
  }

  // Now let's set up our core playback methods
  
  /// Play a specific song by index
  /// 
  /// This is the central method for starting song playback:
  /// 1. Stops current audio
  /// 2. Starts new audio file
  /// 3. Updates UI state
  /// 4. Syncs shuffle position if needed
  /// 5. Resets lyrics display
  /// 6. Loads lyrics if not cached
  Future<void> _playSong(int index) async {
    // Stop any currently playing audio
    await _audioPlayer.stop();
    
    // Start new song (audioplayers expects path without "assets/" prefix)
    await _audioPlayer.play(
      AssetSource(songs[index].replaceFirst("assets/", "")),
    );
    
    // Update core playback state
    setState(() {
      _currentIndex = index;
      _isPlaying = true;
      _currentLyricsIndex = -1; // Start with no lyrics highlighted for smooth sync
    });
    
    // Let's sync up with our Spotify-like shuffle system
    
    // If shuffle is on, update our position in the shuffled playlist
    if (_isShuffleOn && _shuffledPlaylist.isNotEmpty) {
      int shuffledIndexForSong = _shuffledPlaylist.indexOf(index);
      if (shuffledIndexForSong != -1) {
        // Song exists in current shuffle - jump to that position
        _shuffledIndex = shuffledIndexForSong;
      } else {
        // Song not in current shuffle - create new shuffle starting with this song
        _createShuffledPlaylist();
      }
    }
    
    // Let's reset the lyrics display for the new song
    
    // Smoothly scroll lyrics back to top for new song
    if (_lyricsScrollController.hasClients) {
      _lyricsScrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
    
    // Time to load the lyrics for this song (we use lazy loading for better performance)
    
    // Load SRT lyrics file if not already cached
    if (!_srtLyrics.containsKey(index)) {
      _loadSrtFile(index);
    }
    
    // Spotify-like smart preloading for smooth experience
    _preloadUpcomingLyrics();
  }

  /// Toggle between play and pause states
  /// 
  /// Smart logic:
  /// - If playing: pause current song
  /// - If paused with song loaded: resume playback
  /// - If no song loaded: start playing current index
  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      // Currently playing - pause it
      await _audioPlayer.pause();
      setState(() => _isPlaying = false);
    } else {
      // Currently paused - but check if we have a song loaded
      if (_duration == Duration.zero) {
        // No song loaded yet - start playing from current index
        await _playSong(_currentIndex);
      } else {
        // Song is loaded but paused - resume playback
        await _audioPlayer.resume();
        setState(() => _isPlaying = true);
      }
    }
  }

  /// Handle song completion based on repeat mode
  /// 
  /// Repeat modes:
  /// - Mode 0 (Off): Stop at end of playlist or continue to next
  /// - Mode 1 (Repeat All): Always go to next song (loops playlist)
  /// - Mode 2 (Repeat One): Replay the same song
  void _handleSongComplete() {
    setState(() {
      _position = Duration.zero;
      _isPlaying = false;
    });
    
    // Apply repeat mode logic
    if (_repeatMode == 2) { 
      // Repeat One: replay current song
      _playSong(_currentIndex);
    } else if (_repeatMode == 1) { 
      // Repeat All: always go to next (loops playlist)
      _nextSong();
    } else { 
      // No Repeat: only continue if not at end of playlist
      if (_currentIndex < songs.length - 1) {
        _nextSong();
      }
    }
  }

  /// Navigate to next song (respects shuffle mode)
  /// 
  /// Logic:
  /// - If shuffle ON: move to next position in shuffled playlist
  /// - If shuffle OFF: move to next index (wraps around at end)
  void _nextSong() {
    int nextIndex;
    if (_isShuffleOn) {
      // Navigate through persistent shuffled playlist
      _shuffledIndex = (_shuffledIndex + 1) % _shuffledPlaylist.length;
      nextIndex = _shuffledPlaylist[_shuffledIndex];
    } else {
      // Standard sequential navigation (wraps at end)
      nextIndex = (_currentIndex + 1) % songs.length;
    }
    _playSong(nextIndex);
  }

  /// Navigate to previous song (respects shuffle mode)
  /// Logic:
  /// - If shuffle ON: move to previous position in shuffled playlist
  /// - If shuffle OFF: move to previous index (wraps around at beginning)
  void _prevSong() {
    int prevIndex;
    if (_isShuffleOn) {
      // Navigate backwards through persistent shuffled playlist
      _shuffledIndex = (_shuffledIndex - 1 + _shuffledPlaylist.length) % _shuffledPlaylist.length;
      prevIndex = _shuffledPlaylist[_shuffledIndex];
    } else {
      // Standard sequential navigation (wraps at beginning)
      prevIndex = (_currentIndex - 1 + songs.length) % songs.length;
    }
    _playSong(prevIndex);
  }

  
  /// Toggle shuffle mode on/off (Spotify-like behavior)
  /// 
  /// When turning ON:
  /// - Creates a persistent shuffled playlist starting with current song
  /// - All next/prev navigation uses this fixed order
  /// 
  /// When turning OFF:
  /// - Clears shuffled playlist
  /// - Returns to sequential navigation
  void _shuffle() {
    setState(() => _isShuffleOn = !_isShuffleOn);
    if (_isShuffleOn) {
      // Enable shuffle: create persistent shuffled playlist
      _createShuffledPlaylist();
    } else {
      // Disable shuffle: clear playlist and return to sequential
      _shuffledPlaylist.clear();
      _shuffledIndex = 0;
    }
  }
  
  /// Create a shuffled playlist starting with the current song
  /// 
  /// Algorithm:
  /// 1. Get all song indices [0, 1, 2, ...]
  /// 2. Remove current playing song from list
  /// 3. Shuffle remaining songs randomly
  /// 4. Create playlist: [currentSong, ...shuffledRemaining]
  /// 5. Set position to 0 (current song)
  /// 
  /// This ensures current song continues playing but future navigation is shuffled
  void _createShuffledPlaylist() {
    // Create list of all possible song indices
    List<int> allIndices = List.generate(songs.length, (index) => index);
    
    // Remove current song so it doesn't appear twice
    allIndices.removeWhere((index) => index == _currentIndex);
    
    // Randomize the order of remaining songs
    allIndices.shuffle(Random());
    
    // Build final playlist: current song first, then shuffled others
    _shuffledPlaylist = [_currentIndex, ...allIndices];
    _shuffledIndex = 0; // We're at position 0 (current song)
  }
  
  // Let's handle our queue popup management
  
  /// Toggle queue popup visibility
  void _toggleQueue() {
    setState(() {
      _showQueue = !_showQueue;
    });
  }
  
  /// Get the current queue order (shuffled or sequential)
  /// 
  /// Returns the list of song indices in the order they will be played
  /// Used by queue popup to show upcoming songs
  List<int> _getQueueOrder() {
    if (_isShuffleOn && _shuffledPlaylist.isNotEmpty) {
      return _shuffledPlaylist;  // Use persistent shuffled order
    } else {
      return List.generate(songs.length, (index) => index);  // Sequential order
    }
  }
  
  /// Get current position within the queue
  /// 
  /// Returns the index within the queue (not the song index)
  /// Used by queue popup to highlight current song
  int _getCurrentQueueIndex() {
    if (_isShuffleOn && _shuffledPlaylist.isNotEmpty) {
      return _shuffledIndex;  // Position in shuffled playlist
    } else {
      return _currentIndex;   // Position in sequential playlist
    }
  }

  /// Cycle through repeat modes: Off → Repeat All → Repeat One → Off
  void _toggleRepeat() {
    setState(() {
      _repeatMode = (_repeatMode + 1) % 3;
    });
  }

  // Time for our lyrics synchronization magic!
  
  /// Update which lyric line should be highlighted based on playback position
  /// 
  /// Spotify-like synchronization with precise timing and smooth transitions
  /// 
  /// Enhanced Algorithm:
  /// 1. Use predictive timing with buffer for smoother transitions
  /// 2. Handle edge cases like instrumental breaks gracefully
  /// 3. Support word-by-word highlighting (future enhancement)
  /// 4. Smooth scroll with momentum-based positioning
  void _updateCurrentLyricsIndex() {
    if (!_srtLyrics.containsKey(_currentIndex)) return;
    
    final lyricsLines = _srtLyrics[_currentIndex]!;
    if (lyricsLines.isEmpty) return;
    
    int newIndex = -1;
    final currentPosition = _position;
    
    // SPOTIFY-STYLE TIMING: Use small buffer for smoother transitions
    const bufferMs = 100; // 100ms lookahead for smoother sync
    final bufferedPosition = Duration(
      milliseconds: currentPosition.inMilliseconds + bufferMs
    );
    
    // PHASE 1: Look for active lyric line (Spotify uses exact timing)
    for (int i = 0; i < lyricsLines.length; i++) {
      final line = lyricsLines[i];
      if (currentPosition >= line.startTime && currentPosition < line.endTime) {
        newIndex = i;
        break;
      }
    }
    
    // PHASE 2: If no active line, find the most appropriate one
    if (newIndex == -1) {
      // Look ahead slightly for upcoming lyrics (Spotify-like prediction)
      for (int i = 0; i < lyricsLines.length; i++) {
        final line = lyricsLines[i];
        if (bufferedPosition >= line.startTime && bufferedPosition < line.endTime) {
          newIndex = i;
          break;
        }
      }
      
      // If still no match, find the last line that should be active
      if (newIndex == -1) {
        for (int i = lyricsLines.length - 1; i >= 0; i--) {
          if (currentPosition >= lyricsLines[i].startTime) {
            // Don't highlight if we're way past the end time (instrumental break)
            final timeSinceEnd = currentPosition.inMilliseconds - lyricsLines[i].endTime.inMilliseconds;
            if (timeSinceEnd < 3000) { // 3 second grace period
              newIndex = i;
            }
            break;
          }
        }
      }
    }
    
    // PHASE 3: Update UI with smooth transition (like Spotify)
    if (newIndex != -1 && _currentLyricsIndex != newIndex) {
      setState(() => _currentLyricsIndex = newIndex);
      // Ensure scroll positioning works for both mobile and desktop
      if (_lyricsScrollController.hasClients) {
        _scrollToCurrentLyricSpotifyStyle(newIndex);
      }
    }
  }

  /// Spotify-style smooth auto-scroll with perfect centering
  /// 
  /// Strategy: Center current lyric precisely in viewport for both mobile and desktop
  /// Uses dynamic timing based on lyric content and responsive design
  void _scrollToCurrentLyricSpotifyStyle(int index) {
    if (!_lyricsScrollController.hasClients || !_srtLyrics.containsKey(_currentIndex)) return;
    
    final lyricsLines = _srtLyrics[_currentIndex]!;
    if (index < 0 || index >= lyricsLines.length) return;
    
    // Dynamic item height calculation for both mobile and desktop
    final baseItemHeight = 70.0;
    final textLength = lyricsLines[index].text.length;
    final lineBreaks = lyricsLines[index].text.split('\n').length;
    final estimatedHeight = baseItemHeight + 
        (textLength > 50 ? 20.0 : 0.0) + 
        ((lineBreaks - 1) * 25.0); // Account for multi-line lyrics
    
    // Perfect centering: place current lyric exactly in center of viewport
    final viewportHeight = _lyricsScrollController.position.viewportDimension;
    final centerOffset = viewportHeight * 0.5; // True center for better lyrics timing
    
    // Calculate position with proper padding consideration for both mobile and desktop
    final paddingTop = 40.0; // Match ListView padding
    // Both mobile and desktop now use the same padding (0.4 for perfect centering)
    final paddingItemHeight = viewportHeight * 0.4;
    final itemStartPosition = paddingTop + paddingItemHeight;
    final targetPosition = itemStartPosition + (index * estimatedHeight) - centerOffset;
    
    // Ensure smooth boundaries with proper clamping
    final maxScroll = _lyricsScrollController.position.maxScrollExtent;
    final minScroll = _lyricsScrollController.position.minScrollExtent;
    final clampedPosition = targetPosition.clamp(minScroll, maxScroll);
    
    // Dynamic animation duration based on scroll distance (Spotify-like)
    final currentScroll = _lyricsScrollController.offset;
    final scrollDistance = (clampedPosition - currentScroll).abs();
    final duration = Duration(
      milliseconds: (250 + (scrollDistance * 0.3)).clamp(150, 500).round()
    );
    
    // Smooth easing for natural feel
    _lyricsScrollController.animateTo(
      clampedPosition,
      duration: duration,
      curve: Curves.easeInOutCubic,
    );
  }

  // Parse SRT lyrics file content
  List<LyricsLine> _parseSrtContent(String content) {
    final lines = content.split('\n');
    final List<LyricsLine> lyricsLines = [];
    
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].contains('-->')) {
        final timeParts = lines[i].split(' --> ');
        if (timeParts.length == 2) {
          final startTime = _parseTimeCode(timeParts[0].trim());
          final endTime = _parseTimeCode(timeParts[1].trim());
          
          // Get the text lines following the timecode
          final textLines = <String>[];
          int j = i + 1;
          while (j < lines.length && lines[j].trim().isNotEmpty) {
            textLines.add(lines[j].trim());
            j++;
          }
          
          if (textLines.isNotEmpty) {
            lyricsLines.add(LyricsLine(
              startTime: startTime,
              endTime: endTime,
              text: textLines.join('\n'),
            ));
          }
        }
      }
    }
    
    return lyricsLines;
  }

  Duration _parseTimeCode(String timeCode) {
    // Parse format: 00:01:23,456 (hours:minutes:seconds,milliseconds)
    final parts = timeCode.split(':');
    if (parts.length != 3) return Duration.zero;
    
    final hours = int.tryParse(parts[0]) ?? 0;
    final minutes = int.tryParse(parts[1]) ?? 0;
    final secondsParts = parts[2].split(',');
    final seconds = int.tryParse(secondsParts[0]) ?? 0;
    final milliseconds = secondsParts.length > 1 ? int.tryParse(secondsParts[1]) ?? 0 : 0;
    
    return Duration(
      hours: hours,
      minutes: minutes,
      seconds: seconds,
      milliseconds: milliseconds,
    );
  }

  Future<void> _loadAllSrtFiles() async {
    for (int i = 0; i < songs.length; i++) {
      await _loadSrtFile(i);
    }
  }

  Future<void> _loadSrtFile(int songIndex) async {
    if (songIndex >= songs.length) return;
    
    try {
      _lyricsLoadingStates[songIndex] = true;
      final srtPath = _getSrtPath(songIndex);
      final srtContent = await rootBundle.loadString(srtPath);
      final parsedLyrics = _parseSrtContent(srtContent);
      
      setState(() {
        _srtLyrics[songIndex] = parsedLyrics;
        _lyricsLoadingStates[songIndex] = false;
      });
      
      print('Loaded SRT for song $songIndex: ${parsedLyrics.length} lines');
    } catch (e) {
      print('Failed to load SRT for song $songIndex: $e');
      setState(() {
        _lyricsLoadingStates[songIndex] = false;
      });
    }
  }

  /// Spotify-like smart preloading of upcoming lyrics
  /// 
  /// Preloads lyrics for next/previous songs based on current playback context
  /// This ensures smooth transitions without loading delays
  void _preloadUpcomingLyrics() {
    final List<int> songsToPreload = [];
    
    if (_isShuffleOn && _shuffledPlaylist.isNotEmpty) {
      // Preload next 2 songs in shuffle order
      final nextIndex = (_shuffledIndex + 1) % _shuffledPlaylist.length;
      final nextNextIndex = (_shuffledIndex + 2) % _shuffledPlaylist.length;
      songsToPreload.addAll([_shuffledPlaylist[nextIndex], _shuffledPlaylist[nextNextIndex]]);
    } else {
      // Preload next and previous songs in sequential order
      final nextSong = (_currentIndex + 1) % songs.length;
      final prevSong = (_currentIndex - 1 + songs.length) % songs.length;
      songsToPreload.addAll([nextSong, prevSong]);
    }
    
    // Load lyrics in background (non-blocking)
    for (final songIndex in songsToPreload) {
      if (!_srtLyrics.containsKey(songIndex) && _lyricsLoadingStates[songIndex] != true) {
        _loadSrtFile(songIndex);
      }
    }
  }

  void _switchToPlayerView() {
    setState(() => _isPlayerView = true);
    _pageController.forward();
    _lyricsController.forward();
  }

  void _switchToPlaylistView() {
    setState(() => _isPlayerView = false);
    _pageController.reverse();
    _lyricsController.reverse();
  }

  // Let's handle our lifecycle and utility methods
  
  @override
  void dispose() {
    // Clean up all resources to prevent memory leaks
    _audioPlayer.dispose();               // Stop audio and release resources
    _pageController.dispose();            // Stop page transition animations
    _lyricsController.dispose();          // Stop lyrics slide animations
    _buttonAnimationController.dispose(); // Stop button press animations
    _lyricsScrollController.dispose();    // Stop lyrics scroll controller
    super.dispose();
  }

  /// Format duration to mm:ss format for display
  /// 
  /// Examples: 
  /// - Duration(minutes: 3, seconds: 45) → "03:45"
  /// - Duration(minutes: 0, seconds: 8) → "00:08"
  /// - Duration(minutes: 12, seconds: 1) → "12:01"
  String _formatTime(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
  }

  // Now it's time to build our amazing user interface!

  /// Main build method with responsive layout detection
  /// 
  /// RESPONSIVE BREAKPOINT: 800px
  /// - Desktop (>800px): Side-by-side layouts, compact controls
  /// - Mobile/Tablet (≤800px): Stacked layouts, touch-friendly controls
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // RESPONSIVE DETECTION: 800px breakpoint
        final isDesktop = constraints.maxWidth > 800;
        
        // LAYOUT SELECTION: Choose appropriate layout based on view mode and device type
        Widget bodyContent;
        if (_isPlayerView) {
          // PLAYER MODE: Show currently playing song with lyrics/controls
          if (isDesktop) {
            bodyContent = _buildDesktopPlayerContent();  // Side-by-side: Album | Lyrics
          } else {
            bodyContent = _buildMobilePlayerView();      // Stacked: Album over Lyrics
          }
        } else {
          // PLAYLIST MODE: Show song list with large album art
          if (isDesktop) {
            bodyContent = _buildPlaylistView();          // Side-by-side: List | Album
          } else {
            bodyContent = _buildMobilePlaylistView();    // Stacked: Album over List
          }
        }
        
        return Scaffold(
          appBar: AppBar(title: Text("Music Player, yes.")),
          backgroundColor: const Color(0xFF1a1a1a), // Dark theme background
          body: SafeArea(
            child: Stack(
              children: [
                // MAIN CONTENT LAYER
                bodyContent,
                
                // OVERLAY LAYER: Queue popup (only shows in player view when toggled)
                if (_showQueue && _isPlayerView)
                  _buildQueuePopup(isDesktop),
                
                // NOTE: Controls are now integrated into layouts, no floating controls needed
              ],
            ),
          ),
        );
      },
    );
  }
  // Listahan ng mga kanta

  /// Desktop playlist view with side-by-side layout
  /// Left: Song list | Right: Large album art display
  Widget _buildPlaylistView() {
    return Row(
      children: [
        // Playlist Section (Left)
        Expanded(
          flex: 3,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Playlist',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: ListView.builder(
                    itemCount: songs.length,
                    itemBuilder: (context, index) {
                      String filename = songs[index].split("/").last.replaceAll('.mp3', '');
                      String artist = 'Unknown Artist';
                      String title = filename;
                      
                      if (filename.contains(' - ')) {
                        List<String> parts = filename.split(' - ');
                        artist = parts[0].trim();
                        title = parts[1].trim();
                      }
                      
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(
                          color: _currentIndex == index 
                            ? Colors.brown.withOpacity(0.2)
                            : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: _currentIndex == index
                            ? Border.all(color: Colors.brown, width: 1)
                            : null,
                        ),
                        child: GestureDetector(
                          onDoubleTap: () {
                            _playSong(index);
                            _switchToPlayerView();
                          },
                          child: ListTile(
                            leading: Hero(
                              tag: 'album_$index',
                              child: Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: Colors.brown.shade100,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: index < cover.length
                                    ? Image.asset(
                                        cover[index],
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) {
                                          return const Icon(Icons.music_note, color: Colors.brown);
                                        },
                                      )
                                    : const Icon(Icons.music_note, color: Colors.brown),
                                ),
                              ),
                            ),
                            title: Text(
                              title,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: _currentIndex == index ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            subtitle: Text(
                              artist,
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            trailing: _currentIndex == index && _isPlaying
                              ? Icon(Icons.equalizer, color: Colors.brown)
                              : null,
                            onTap: () {
                              _playSong(index);
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        
        // Album Art Section (Right) - Clean and minimal
        Expanded(
          flex: 2,
          child: Container(
            padding: const EdgeInsets.all(20), // Reduced padding
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Album art area - centered and clean
                Container(
                  constraints: BoxConstraints(
                    maxWidth: 250,
                    maxHeight: 250,
                  ),
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: GestureDetector(
                      onTap: _switchToPlayerView,
                      child: Hero(
                        tag: 'main_album',
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 15,
                                offset: const Offset(0, 8),
                              ),
                              if (_isPlaying) BoxShadow(
                                color: Colors.brown.withOpacity(0.2),
                                blurRadius: 25,
                                offset: const Offset(0, 0),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: _currentIndex < cover.length
                              ? Image.asset(
                                  cover[_currentIndex],
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      color: Colors.brown.shade100,
                                      child: Icon(
                                        Icons.music_note,
                                        size: 80,
                                        color: Colors.brown,
                                      ),
                                    );
                                  },
                                )
                              : Container(
                                  color: Colors.brown.shade100,
                                  child: Icon(
                                    Icons.music_note,
                                    size: 80,
                                    color: Colors.brown,
                                  ),
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                
                const SizedBox(height: 30), // More space for clean look
                
                // Song info - clean and minimal
                _buildPlaylistSongInfo(),
                
                const SizedBox(height: 20),
                
                // Controls - clean and minimal
                _buildPlaylistControls(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Desktop player view
  /// Left: Album art and song info | Right: Lyrics display
  /// Controls are handled separately sa bottomNavigationBar
  Widget _buildDesktopPlayerContent() {
    return Row(
      children: [
        // Album Art Section (Left)
        Expanded(
          flex: 1,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // Back button
                Align(
                  alignment: Alignment.topLeft,
                  child: IconButton(
                    onPressed: _switchToPlaylistView,
                    icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30),
                  ),
                ),
                
                // Album art
                Expanded(
                  child: Center(
                    child: Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(25),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.4),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(25),
                        child: _currentIndex < cover.length
                          ? Image.asset(
                              cover[_currentIndex],
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  color: Colors.brown.shade200,
                                  child: const Icon(
                                    Icons.music_note,
                                    size: 100,
                                    color: Colors.brown,
                                  ),
                                );
                              },
                            )
                          : Container(
                              color: Colors.brown.shade200,
                              child: const Icon(
                                Icons.music_note,
                                size: 100,
                                color: Colors.brown,
                              ),
                            ),
                      ),
                    ),
                  ),
                ),
                
                // Song info
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: _buildCurrentSongInfo(),
                ),
              ],
            ),
          ),
        ),
        
        // Lyrics Section (Right)
        Expanded(
          flex: 1,
          child: Container(
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.3),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lyrics',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: _buildLyricsDisplay(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Mobile-specific responsive layouts
  // MOBILE/TABLET LAYOUTS


  /// Mobile playlist view with vertical stacked layout
  Widget _buildMobilePlaylistView() {
    return Column(
      children: [
        // Main scrollable content
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: [
                // Album art section
                Container(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: GestureDetector(
                      onTap: _switchToPlayerView,
                      child: Hero(
                        tag: 'main_album',
                        child: Container(
                          width: 200,
                          height: 200,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.3),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                              if (_isPlaying) BoxShadow(
                                color: Colors.brown.withOpacity(0.3),
                                blurRadius: 30,
                                offset: const Offset(0, 0),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: _currentIndex < cover.length
                              ? Image.asset(
                                  cover[_currentIndex],
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      color: Colors.brown.shade100,
                                      child: const Icon(
                                        Icons.music_note,
                                        size: 80,
                                        color: Colors.brown,
                                      ),
                                    );
                                  },
                                )
                              : Container(
                                  color: Colors.brown.shade100,
                                  child: const Icon(
                                    Icons.music_note,
                                    size: 80,
                                    color: Colors.brown,
                                  ),
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                
                // Song info
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _buildPlaylistSongInfo(),
                ),
                
                // Playlist section
                Container(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Playlist',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: songs.length,
                        itemBuilder: (context, index) {
                          String filename = songs[index].split("/").last.replaceAll('.mp3', '');
                          String artist = 'Unknown Artist';
                          String title = filename;
                          
                          if (filename.contains(' - ')) {
                            List<String> parts = filename.split(' - ');
                            artist = parts[0].trim();
                            title = parts[1].trim();
                          }
                          
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            decoration: BoxDecoration(
                              color: _currentIndex == index 
                                ? Colors.brown.withOpacity(0.2)
                                : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: _currentIndex == index
                                ? Border.all(color: Colors.brown, width: 1)
                                : null,
                            ),
                            child: GestureDetector(
                              onTap: () => _playSong(index),
                              onDoubleTap: () {
                                _playSong(index);
                                _switchToPlayerView();
                              },
                              child: ListTile(
                                leading: Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    color: Colors.brown.shade100,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: index < cover.length
                                      ? Image.asset(
                                          cover[index],
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) {
                                            return const Icon(Icons.music_note, color: Colors.brown);
                                          },
                                        )
                                      : const Icon(Icons.music_note, color: Colors.brown),
                                  ),
                                ),
                                title: Text(
                                  title,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: _currentIndex == index ? FontWeight.bold : FontWeight.normal,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  artist,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: _currentIndex == index && _isPlaying
                                  ? Icon(Icons.equalizer, color: Colors.brown)
                                  : null,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                
                // Bottom padding to prevent content from being hidden behind controls
                const SizedBox(height: 50),
              ],
            ),
          ),
        ),
        
        // Fixed bottom controls
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1a1a1a),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: _buildPlaylistControls(),
        ),
      ],
    );
  }

  /// Mobile player view with scrollable content and integrated controls
  /// Layout: Back button, Album art, Song info, Progress bar, Controls, Lyrics
  Widget _buildMobilePlayerView() {
    return Column(
      children: [
        // Scrollable content
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              children: [
                // Back button
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: _switchToPlaylistView,
                        icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30),
                      ),
                    ],
                  ),
                ),
                
                // Album art
                Container(
                  padding: const EdgeInsets.all(20),
                  child: Hero(
                    tag: 'main_album',
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final size = (constraints.maxWidth * 0.8).clamp(200.0, 300.0);
                        return Container(
                          width: size,
                          height: size,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(25),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.4),
                                blurRadius: 30,
                                offset: const Offset(0, 15),
                              ),
                              if (_isPlaying) BoxShadow(
                                color: Colors.brown.withOpacity(0.4),
                                blurRadius: 40,
                                offset: const Offset(0, 0),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(25),
                            child: _currentIndex < cover.length
                              ? Image.asset(
                                  cover[_currentIndex],
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      color: Colors.brown.shade100,
                                      child: Icon(
                                        Icons.music_note,
                                        size: size * 0.4,
                                        color: Colors.brown,
                                      ),
                                    );
                                  },
                                )
                              : Container(
                                  color: Colors.brown.shade100,
                                  child: Icon(
                                    Icons.music_note,
                                    size: size * 0.4,
                                    color: Colors.brown,
                                  ),
                                ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                
                // Song info and progress
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _buildCurrentSongInfo(),
                ),
                
                const SizedBox(height: 20),
                
                // Lyrics section - expandable
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Lyrics',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Lyrics content with flexible height for proper scrolling
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.6, // Give more space for lyrics
                        child: _buildMobileLyricsDisplay(),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCurrentSongInfo() {
    String filename = '';
    String artist = 'Unknown Artist';
    String title = 'No Song Selected';
    
    if (_currentIndex >= 0 && _currentIndex < songs.length) {
      filename = songs[_currentIndex].split("/").last.replaceAll('.mp3', '');
      if (filename.contains(' - ')) {
        List<String> parts = filename.split(' - ');
        artist = parts[0].trim();
        title = parts[1].trim();
      } else {
        title = filename;
      }
    }

    return Column(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Text(
          artist,
          style: TextStyle(
            color: Colors.white70,
            fontSize: 18,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        _buildProgressBar(),
        const SizedBox(height: 30),
        // Controls directly under the progress bar for both desktop and mobile
        if (_isPlayerView)
          MediaQuery.of(context).size.width > 850
            ? _buildPlayerControlsCompact()
            : _buildPlayerControlsFullWidth(),
      ],
    );
  }

  /// Song info for playlist views without progress bar and timestamps
  Widget _buildPlaylistSongInfo() {
    String filename = '';
    String artist = 'Unknown Artist';
    String title = 'No Song Selected';
    
    if (_currentIndex >= 0 && _currentIndex < songs.length) {
      filename = songs[_currentIndex].split("/").last.replaceAll('.mp3', '');
      if (filename.contains(' - ')) {
        List<String> parts = filename.split(' - ');
        artist = parts[0].trim();
        title = parts[1].trim();
      } else {
        title = filename;
      }
    }

    return Column(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Text(
          artist,
          style: TextStyle(
            color: Colors.white70,
            fontSize: 18,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildProgressBar() {
    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: Colors.brown,
            inactiveTrackColor: Colors.brown.withOpacity(0.3),
            thumbColor: Colors.brown,
            overlayColor: Colors.brown.withOpacity(0.2),
            trackHeight: 4,
            thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
          ),
          child: Slider(
            value: _position.inSeconds.toDouble(),
            max: _duration.inSeconds.toDouble() > 0
                ? _duration.inSeconds.toDouble()
                : 1,
            onChanged: (value) async {
              final position = Duration(seconds: value.toInt());
              await _audioPlayer.seek(position);
              // Update lyrics when seeking
              setState(() {
                _position = position;
              });
              _updateCurrentLyricsIndex();
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  _formatTime(_position),
                  style: TextStyle(
                    color: Colors.white70, 
                    fontSize: 12,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  _formatTime(_duration),
                  style: TextStyle(
                    color: Colors.white70, 
                    fontSize: 12,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlaylistControls() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: Icon(Icons.skip_previous, color: Colors.white, size: 24),
            onPressed: _prevSong,
            splashRadius: 20,
            tooltip: 'Previous',
          ),
          const SizedBox(width: 8),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.brown,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: Icon(
                _isPlaying ? Icons.pause : Icons.play_arrow,
                size: 24,
                color: Colors.white,
              ),
              onPressed: _togglePlayPause,
              tooltip: _isPlaying ? 'Pause' : 'Play',
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(Icons.skip_next, color: Colors.white, size: 24),
            onPressed: _nextSong,
            splashRadius: 20,
            tooltip: 'Next',
          ),
          const SizedBox(width: 16),
          IconButton(
            icon: Icon(Icons.fullscreen, color: Colors.white, size: 20),
            onPressed: _switchToPlayerView,
            splashRadius: 18,
            tooltip: 'Now Playing View',
          ),
        ],
      ),
    );
  }

  /// Queue popup overlay - Spotify-like design
  Widget _buildQueuePopup(bool isDesktop) {
    final queueOrder = _getQueueOrder();
    final currentQueueIndex = _getCurrentQueueIndex();
    
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.7),
        child: Center(
          child: Container(
            width: isDesktop ? 500 : MediaQuery.of(context).size.width * 0.9,
            height: isDesktop ? 600 : MediaQuery.of(context).size.height * 0.7,
            decoration: BoxDecoration(
              color: const Color(0xFF1a1a1a),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white24, width: 1),
            ),
            child: Column(
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.white24, width: 1)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Queue',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        onPressed: _toggleQueue,
                        icon: Icon(Icons.close, color: Colors.white, size: 28),
                        splashRadius: 20,
                      ),
                    ],
                  ),
                ),
                
                // Queue content
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    itemCount: queueOrder.length,
                    itemBuilder: (context, index) {
                      final songIndex = queueOrder[index];
                      final isCurrentSong = index == currentQueueIndex;
                      final isPastSong = index < currentQueueIndex;
                      
                      String filename = songs[songIndex].split("/").last.replaceAll('.mp3', '');
                      String artist = 'Unknown Artist';
                      String title = filename;
                      
                      if (filename.contains(' - ')) {
                        List<String> parts = filename.split(' - ');
                        artist = parts[0].trim();
                        title = parts[1].trim();
                      }
                      
                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                        decoration: BoxDecoration(
                          color: isCurrentSong 
                            ? Colors.brown.withOpacity(0.3) 
                            : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: isCurrentSong 
                            ? Border.all(color: Colors.brown, width: 1)
                            : null,
                        ),
                        child: ListTile(
                          leading: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: Colors.brown.shade100,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: songIndex < cover.length
                                ? Image.asset(
                                    cover[songIndex],
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Icon(Icons.music_note, color: Colors.brown);
                                    },
                                  )
                                : Icon(Icons.music_note, color: Colors.brown),
                            ),
                          ),
                          title: Text(
                            title,
                            style: TextStyle(
                              color: isCurrentSong ? Colors.white : 
                                     isPastSong ? Colors.white60 : Colors.white,
                              fontWeight: isCurrentSong ? FontWeight.bold : FontWeight.normal,
                              fontSize: 16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            artist,
                            style: TextStyle(
                              color: isCurrentSong ? Colors.white70 : 
                                     isPastSong ? Colors.white38 : Colors.white70,
                              fontSize: 14,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isCurrentSong)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.brown,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    'Now Playing',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                )
                              else if (!isPastSong)
                                Text(
                                  '${index - currentQueueIndex}',
                                  style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 14,
                                  ),
                                ),
                              if (isCurrentSong && _isPlaying)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: Icon(Icons.equalizer, color: Colors.brown, size: 20),
                                ),
                            ],
                          ),
                          onTap: () {
                            if (!isCurrentSong) {
                              _playSong(songIndex);
                              _toggleQueue(); // Close queue after selection
                            }
                          },
                        ),
                      );
                    },
                  ),
                ),
                
                // Footer info
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: Colors.white24, width: 1)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _isShuffleOn ? Icons.shuffle : Icons.format_list_numbered,
                        color: Colors.white70,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isShuffleOn ? 'Shuffled' : 'Sequential',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Text(
                        '${queueOrder.length} songs',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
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
    );
  }

  IconData _getRepeatIcon() {
    switch (_repeatMode) {
      case 1: return Icons.repeat;
      case 2: return Icons.repeat_one;
      default: return Icons.repeat;
    }
  }

  Widget _buildLyricsDisplay() {
    // Check loading state
    if (_lyricsLoadingStates[_currentIndex] == true) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.brown),
            const SizedBox(height: 16),
            Text(
              'Loading lyrics...',
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
          ],
        ),
      );
    }

    // Check if we have SRT lyrics for current song
    if (_srtLyrics.containsKey(_currentIndex) && _srtLyrics[_currentIndex]!.isNotEmpty) {
      final lyricsLines = _srtLyrics[_currentIndex]!;
      
      return ListView.builder(
        controller: _lyricsScrollController,
        physics: const BouncingScrollPhysics(),
        itemCount: lyricsLines.length + 2, // Add padding items for better scrolling
        padding: const EdgeInsets.symmetric(vertical: 40),
        itemBuilder: (context, index) {
          // Add padding at start and end for perfect centering
          if (index == 0 || index == lyricsLines.length + 1) {
            return SizedBox(height: MediaQuery.of(context).size.height * 0.4); // Increased for better centering
          }
          
          final lyricsIndex = index - 1;
          final isActive = lyricsIndex == _currentLyricsIndex;
          final isPrevious = lyricsIndex < _currentLyricsIndex;
          final isNext = lyricsIndex > _currentLyricsIndex;
          
          // Calculate distance from active line for opacity effects
          final distance = (lyricsIndex - _currentLyricsIndex).abs();
          final opacity = isActive 
            ? 1.0 
            : isPrevious 
              ? (0.4 + (0.2 / (distance + 1))).clamp(0.2, 0.6)
              : (0.5 + (0.3 / (distance + 1))).clamp(0.3, 0.8);
          
          return AnimatedContainer(
            duration: const Duration(milliseconds: 350), // Spotify-like quick transitions
            curve: Curves.easeInOutCubic,
            padding: EdgeInsets.symmetric(
              vertical: isActive ? 20 : 12, 
              horizontal: 20
            ),
            margin: EdgeInsets.symmetric(
              vertical: isActive ? 12 : 6, 
              horizontal: 16
            ),
            decoration: BoxDecoration(
              // Spotify uses subtle background highlighting
              color: isActive 
                ? Colors.brown.withOpacity(0.15) 
                : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              // Remove border for cleaner Spotify-like look
              border: null,
              // Spotify uses very subtle shadows
              boxShadow: isActive ? [
                BoxShadow(
                  color: Colors.brown.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                )
              ] : null,
            ),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 350),
              style: TextStyle(
                // Spotify color scheme: white for active, grays for inactive
                color: isActive 
                  ? Colors.white 
                  : isPrevious 
                    ? Colors.white.withOpacity(0.5)
                    : Colors.white.withOpacity(0.7),
                fontSize: isActive ? 24 : (isNext && distance == 1) ? 18 : 16, // Bigger active text like Spotify
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400, // Spotify uses medium weights
                height: 1.5, // Tighter line height like Spotify
                letterSpacing: isActive ? 0.3 : 0,
                // Spotify uses subtle text shadows
                shadows: isActive ? [
                  Shadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  )
                ] : null,
              ),
              child: AnimatedScale(
                duration: const Duration(milliseconds: 350),
                scale: isActive ? 1.05 : 1.0, // Subtle scale effect like Spotify
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 350),
                  opacity: opacity,
                  child: Text(
                    lyricsLines[lyricsIndex].text,
                    textAlign: TextAlign.center,
                    maxLines: null,
                    style: TextStyle(
                      // Add subtle text stroke for better readability (Spotify-like)
                      shadows: [
                        Shadow(
                          color: Colors.black.withOpacity(0.8),
                          blurRadius: 2,
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    } else {
      // Show no lyrics available message
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.3),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white24, width: 1),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.lyrics_outlined,
                    color: Colors.white38,
                    size: 72,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'No Lyrics Available',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'To add synchronized lyrics, place an .srt file in assets/lyrics/ with the same name as your song.\n\nExample: "Song Name.srt"',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      height: 1.6,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
  }

  // Mobile-specific lyrics display with perfect centering
  Widget _buildMobileLyricsDisplay() {
    // Check loading state
    if (_lyricsLoadingStates[_currentIndex] == true) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.brown),
            const SizedBox(height: 16),
            Text(
              'Loading lyrics...',
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
          ],
        ),
      );
    }

    // Check if we have SRT lyrics for current song
    if (_srtLyrics.containsKey(_currentIndex) && _srtLyrics[_currentIndex]!.isNotEmpty) {
      final lyricsLines = _srtLyrics[_currentIndex]!;
      
      return ListView.builder(
        controller: _lyricsScrollController,
        physics: const BouncingScrollPhysics(),
        itemCount: lyricsLines.length + 2, // Add padding for centering
        padding: const EdgeInsets.symmetric(vertical: 40),
        itemBuilder: (context, index) {
          // Add padding at start and end for perfect centering (same as desktop)
          if (index == 0 || index == lyricsLines.length + 1) {
            return SizedBox(height: MediaQuery.of(context).size.height * 0.4); // Same as desktop
          }
          
          final lyricsIndex = index - 1;
          final isActive = lyricsIndex == _currentLyricsIndex;
          final isPrevious = lyricsIndex < _currentLyricsIndex;
          
          // Calculate distance and opacity (same as desktop)
          final distance = (lyricsIndex - _currentLyricsIndex).abs();
          final isNext = lyricsIndex > _currentLyricsIndex;
          final opacity = isActive 
            ? 1.0 
            : isPrevious 
              ? (0.4 + (0.2 / (distance + 1))).clamp(0.2, 0.6)
              : (0.5 + (0.3 / (distance + 1))).clamp(0.3, 0.8);

          return AnimatedContainer(
            duration: const Duration(milliseconds: 350), // Spotify-like quick transitions
            curve: Curves.easeInOutCubic,
            padding: EdgeInsets.symmetric(
              vertical: isActive ? 20 : 12, 
              horizontal: 20
            ),
            margin: EdgeInsets.symmetric(
              vertical: isActive ? 12 : 6, 
              horizontal: 16
            ),
            decoration: BoxDecoration(
              // Spotify uses subtle background highlighting (same as desktop)
              color: isActive 
                ? Colors.brown.withOpacity(0.15) 
                : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              // Remove border for cleaner Spotify-like look (same as desktop)
              border: null,
              // Spotify uses very subtle shadows (same as desktop)
              boxShadow: isActive ? [
                BoxShadow(
                  color: Colors.brown.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                )
              ] : null,
            ),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 350),
              style: TextStyle(
                // Spotify color scheme: white for active, grays for inactive (same as desktop)
                color: isActive 
                  ? Colors.white 
                  : isPrevious 
                    ? Colors.white.withOpacity(0.5)
                    : Colors.white.withOpacity(0.7),
                fontSize: isActive ? 22 : (isNext && distance == 1) ? 17 : 15, // Scaled down for mobile
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400, // Spotify uses medium weights
                height: 1.5, // Tighter line height like Spotify
                letterSpacing: isActive ? 0.3 : 0,
                // Spotify uses subtle text shadows (same as desktop)
                shadows: isActive ? [
                  Shadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  )
                ] : null,
              ),
              child: AnimatedScale(
                duration: const Duration(milliseconds: 350),
                scale: isActive ? 1.05 : 1.0, // Subtle scale effect like Spotify (same as desktop)
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 350),
                  opacity: opacity,
                  child: Text(
                    lyricsLines[lyricsIndex].text,
                    textAlign: TextAlign.center,
                    maxLines: null,
                    style: TextStyle(
                      // Add subtle text stroke for better readability (Spotify-like)
                      shadows: [
                        Shadow(
                          color: Colors.black.withOpacity(0.8),
                          blurRadius: 2,
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    } else {
      // Show no lyrics available message
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.3),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white24, width: 1),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lyrics_outlined,
                    color: Colors.white38,
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No Lyrics Available',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Add .srt files to assets/lyrics/',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
  }



  // Finally, let's build our player controls

  /// Compact controls for desktop - centered with max width constraint
  /// Styled to match the design with larger, more prominent buttons
  Widget _buildPlayerControlsCompact() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Shuffle button
        IconButton(
          icon: Icon(
            Icons.shuffle,
            color: _isShuffleOn ? Colors.brown : Colors.white,
            size: 24,
          ),
          onPressed: _shuffle,
          splashRadius: 24,
          tooltip: 'Shuffle',
        ),

        const SizedBox(width: 20),

        // Previous song
        IconButton(
          icon: Icon(Icons.skip_previous, color: Colors.white, size: 32),
          onPressed: _prevSong,
          splashRadius: 28,
          tooltip: 'Previous',
        ),

        const SizedBox(width: 20),

        // Play/pause button with custom styling
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: Colors.brown,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.brown.withOpacity(0.4),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: IconButton(
            icon: Icon(
              _isPlaying ? Icons.pause : Icons.play_arrow,
              size: 32,
              color: Colors.white,
            ),
            onPressed: _togglePlayPause,
            splashRadius: 28,
            tooltip: _isPlaying ? 'Pause' : 'Play',
            padding: EdgeInsets.zero,
          ),
        ),

        const SizedBox(width: 20),

        // Next song
        IconButton(
          icon: Icon(Icons.skip_next, color: Colors.white, size: 32),
          onPressed: _nextSong,
          splashRadius: 28,
          tooltip: 'Next',
        ),

        const SizedBox(width: 20),

        // Repeat button
        IconButton(
          icon: Icon(
            _getRepeatIcon(),
            color: _repeatMode > 0 ? Colors.brown : Colors.white,
            size: 24,
          ),
          onPressed: _toggleRepeat,
          splashRadius: 24,
          tooltip: 'Repeat',
        ),

        const SizedBox(width: 20),

        // Queue button
        IconButton(
          icon: Icon(
            Icons.queue_music,
            color: _showQueue ? Colors.brown : Colors.white,
            size: 24,
          ),
          onPressed: _toggleQueue,
          splashRadius: 24,
          tooltip: 'Queue',
        ),
      ],
    );
  }

  /// Full-width controls for mobile - spans entire screen width
  /// Used in bottomNavigationBar with full padding
  Widget _buildPlayerControlsFullWidth() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // Shuffle button
        IconButton(
          icon: Icon(
            Icons.shuffle,
            color: _isShuffleOn ? Colors.brown : Colors.white,
            size: 28,
          ),
          onPressed: _shuffle,
          splashRadius: 28,
          tooltip: 'Shuffle',
        ),

        // Previous song
        IconButton(
          icon: Icon(Icons.skip_previous, color: Colors.white, size: 36),
          onPressed: _prevSong,
          splashRadius: 28,
          tooltip: 'Previous',
        ),

        // Play/pause button with custom styling
        Container(
          decoration: BoxDecoration(
            color: Colors.brown,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.brown.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: IconButton(
            icon: Icon(
              _isPlaying ? Icons.pause : Icons.play_arrow,
              size: 36,
              color: Colors.white,
            ),
            onPressed: _togglePlayPause,
            splashRadius: 28,
            tooltip: _isPlaying ? 'Pause' : 'Play',
          ),
        ),

        // Next song
        IconButton(
          icon: Icon(Icons.skip_next, color: Colors.white, size: 36),
          onPressed: _nextSong,
          splashRadius: 28,
          tooltip: 'Next',
        ),

        // Repeat button
        IconButton(
          icon: Icon(
            _getRepeatIcon(),
            color: _repeatMode > 0 ? Colors.brown : Colors.white,
            size: 28,
          ),
          onPressed: _toggleRepeat,
          splashRadius: 28,
          tooltip: 'Repeat',
        ),

        // Queue button
        IconButton(
          icon: Icon(
            Icons.queue_music,
            color: _showQueue ? Colors.brown : Colors.white,
            size: 28,
          ),
          onPressed: _toggleQueue,
          splashRadius: 28,
          tooltip: 'Queue',
        ),
      ],
    );
  }
}
