part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  محركا التشغيل (نفس تصميم TOTV — واجهة واحدة فوق محركين):
//   • NativeEngine — مشغّل آبل الأصلي (AVPlayer عبر video_player):
//       الأسلس لـ HLS وmp4، استهلاك أقل للبطارية، يدعم AirPlay
//   • MpvEngine — libmpv (media_kit): كل الصيغ الأخرى TS/MKV/AVI/AC3/DTS
//       + مسارات صوت وترجمة وجودة متعددة
//  الاختيار تلقائي حسب الصيغة، وإن فشل محرك يجرب المشغّل الآخر تلقائياً
// ════════════════════════════════════════════════════════════════════
enum EngineKind { native, mpv }

class EngineTrack {
  final String id, label;
  final Object raw;
  const EngineTrack(this.id, this.label, this.raw);
}

const Map<String, String> kStreamHeaders = {'User-Agent': 'TOTVPlayer/1.0 (iPhone; iOS) AppleCoreMedia'};

/// المحرك المناسب للرابط
EngineKind engineFor(String url) {
  if (kIsWeb) return EngineKind.native;
  if (Settings.engine == 'native') return EngineKind.native;
  if (Settings.engine == 'mpv') return EngineKind.mpv;
  final u = url.toLowerCase().split('?').first;
  const native = ['.m3u8', '.mp4', '.m4v', '.mov'];
  return native.any(u.endsWith) ? EngineKind.native : EngineKind.mpv;
}

abstract class PlayerEngine {
  EngineKind get kind;
  void Function(bool)? onPlaying, onBuffering;
  void Function(Duration)? onPosition, onDuration, onBuffer;
  VoidCallback? onCompleted, onFirstFrame, onTracks, onSurface;
  void Function(String)? onError;

  Future<void> init();
  Future<void> open(String url, {Duration? start, required bool live});
  Future<void> play();
  Future<void> pause();
  Future<void> playOrPause();
  Future<void> seek(Duration t);
  Future<void> setRate(double r);
  bool get playing;
  bool get supportsTracks;
  List<EngineTrack> audioTracks() => const [];
  List<EngineTrack> subtitleTracks() => const [];
  List<EngineTrack> videoTracks() => const [];
  String? get currentAudio => null;
  String? get currentSubtitle => null;
  String? get currentVideo => null;
  Future<void> selectAudio(EngineTrack t) async {}
  Future<void> selectSubtitle(EngineTrack? t) async {}
  Future<void> selectVideo(EngineTrack? t) async {}
  Widget view({required BoxFit fit});
  Future<void> dispose();

  static PlayerEngine create(EngineKind k, {required String title, required bool live}) =>
      (kIsWeb || k == EngineKind.native) ? NativeEngine() : MpvEngine(title: title, live: live);
}

// ── مشغّل آبل الأصلي ─────────────────────────────────────────────────
class NativeEngine extends PlayerEngine {
  @override
  EngineKind get kind => EngineKind.native;
  VideoPlayerController? _c;
  int _gen = 0;
  bool _live = false, _p = false, _b = false, _first = false, _done = false, _errSent = false;
  Duration _d = Duration.zero;
  double _rate = 1;

  @override
  Future<void> init() async {}

  @override
  Future<void> open(String url, {Duration? start, required bool live}) async {
    final gen = ++_gen;
    _live = live;
    _c?.removeListener(_onValue);
    try { await _c?.pause(); } catch (_) {}
    final c = VideoPlayerController.networkUrl(
      Uri.parse(url),
      formatHint: url.toLowerCase().contains('.m3u8') ? VideoFormat.hls : null,
      httpHeaders: kIsWeb ? const {} : kStreamHeaders,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false, allowBackgroundPlayback: false),
    );
    try {
      await c.initialize().timeout(const Duration(seconds: 25));
    } catch (e) {
      try { await c.dispose(); } catch (_) {}
      if (gen == _gen) onError?.call('$e');
      return;
    }
    if (gen != _gen) { try { await c.dispose(); } catch (_) {} return; }
    final old = _c;
    _c = c;
    _p = false; _b = false; _first = false; _done = false; _errSent = false; _d = Duration.zero;
    c.addListener(_onValue);
    try {
      if (_rate != 1 && !live) await c.setPlaybackSpeed(_rate);
      if (start != null && !live && start > Duration.zero) await c.seekTo(start);
      await c.play();
    } catch (e) {
      if (gen == _gen) onError?.call('$e');
    }
    onSurface?.call();
    if (old != null) Future.delayed(const Duration(milliseconds: 250), () { try { old.dispose(); } catch (_) {} });
  }

  void _onValue() {
    final c = _c;
    if (c == null) return;
    final v = c.value;
    if (v.hasError) {
      if (!_errSent) { _errSent = true; onError?.call(v.errorDescription ?? 'playback error'); }
      return;
    }
    if (v.isPlaying != _p) { _p = v.isPlaying; onPlaying?.call(_p); }
    if (v.isBuffering != _b) { _b = v.isBuffering; onBuffering?.call(_b); }
    onPosition?.call(v.position);
    if (!_live && v.duration != _d && v.duration > Duration.zero) { _d = v.duration; onDuration?.call(_d); }
    if (v.buffered.isNotEmpty) onBuffer?.call(v.buffered.last.end);
    if (!_first && v.isInitialized && (v.isPlaying || v.position > Duration.zero)) { _first = true; onFirstFrame?.call(); }
    if (!_live && !_done && _d > Duration.zero && !v.isPlaying && v.position >= _d - const Duration(milliseconds: 600)) {
      _done = true;
      onCompleted?.call();
    }
  }

  @override
  Future<void> play() async { _done = false; await _c?.play(); }
  @override
  Future<void> pause() async => _c?.pause();
  @override
  Future<void> playOrPause() async { final c = _c; if (c == null) return; c.value.isPlaying ? await c.pause() : await play(); }
  @override
  Future<void> seek(Duration t) async { _done = false; await _c?.seekTo(t); }
  @override
  Future<void> setRate(double r) async { _rate = r; if (!_live) await _c?.setPlaybackSpeed(r); }
  @override
  bool get playing => _c?.value.isPlaying ?? false;
  @override
  bool get supportsTracks => false;

  @override
  Widget view({required BoxFit fit}) {
    final c = _c;
    if (c == null || !c.value.isInitialized) return const ColoredBox(color: Colors.black);
    return ColoredBox(color: Colors.black, child: SizedBox.expand(child: FitVideo(c, fit: fit)));
  }

  @override
  Future<void> dispose() async {
    _gen++;
    final c = _c;
    _c = null;
    c?.removeListener(_onValue);
    try { await c?.dispose(); } catch (_) {}
  }
}

class FitVideo extends StatelessWidget {
  final VideoPlayerController c;
  final BoxFit fit;
  const FitVideo(this.c, {super.key, this.fit = BoxFit.contain});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, bc) {
        final s = c.value.size;
        final ar = s.width > 0 && s.height > 0 ? s.width / s.height : 16 / 9;
        if (!bc.hasBoundedWidth || !bc.hasBoundedHeight) return AspectRatio(aspectRatio: ar, child: VideoPlayer(c));
        final bw = bc.maxWidth, bh = bc.maxHeight;
        final wider = bh <= 0 || bw / bh > ar;
        double w, h;
        switch (fit) {
          case BoxFit.fill:
            w = bw; h = bh;
          case BoxFit.cover:
            if (wider) { w = bw; h = bw / ar; } else { h = bh; w = bh * ar; }
          default:
            if (wider) { h = bh; w = bh * ar; } else { w = bw; h = bw / ar; }
        }
        return ClipRect(child: OverflowBox(minWidth: w, maxWidth: w, minHeight: h, maxHeight: h,
            child: SizedBox(width: w, height: h, child: VideoPlayer(c))));
      });
}

// ── libmpv ─────────────────────────────────────────────────────────────
class MpvEngine extends PlayerEngine {
  final String title;
  final bool live;
  MpvEngine({required this.title, required this.live});
  @override
  EngineKind get kind => EngineKind.mpv;
  mk.Player? _p;
  mkv.VideoController? _vc;
  final List<StreamSubscription> _subs = [];
  bool _first = false;

  @override
  Future<void> init() async {
    final p = mk.Player(configuration: mk.PlayerConfiguration(
      title: title,
      bufferSize: live ? 32 * 1024 * 1024 : 96 * 1024 * 1024,
      logLevel: mk.MPVLogLevel.warn,
    ));
    _p = p;
    _vc = mkv.VideoController(p, configuration: const mkv.VideoControllerConfiguration(enableHardwareAcceleration: true));
    await _props({'network-timeout': '20', 'cache': 'yes', 'keep-open': 'yes', 'user-agent': kStreamHeaders['User-Agent']!});
    _subs.addAll([
      p.stream.playing.listen((v) => onPlaying?.call(v)),
      p.stream.buffering.listen((v) => onBuffering?.call(v)),
      p.stream.position.listen((v) {
        onPosition?.call(v);
        if (!_first && v > const Duration(milliseconds: 400)) { _first = true; onFirstFrame?.call(); }
      }),
      p.stream.duration.listen((v) { if (!live) onDuration?.call(v); }),
      p.stream.buffer.listen((v) => onBuffer?.call(v)),
      p.stream.completed.listen((v) { if (v && !live) onCompleted?.call(); }),
      p.stream.error.listen((e) => onError?.call(e)),
      p.stream.tracks.listen((_) => onTracks?.call()),
      p.stream.width.listen((w) { if ((w ?? 0) > 0 && !_first) { _first = true; onFirstFrame?.call(); } }),
    ]);
  }

  Future<void> _props(Map<String, String> m) async {
    final np = _p?.platform;
    if (np is! mk.NativePlayer) return;
    for (final e in m.entries) {
      try { await (np as dynamic).setProperty(e.key, e.value); } catch (_) {}
    }
  }

  @override
  Future<void> open(String url, {Duration? start, required bool live}) async {
    final p = _p;
    if (p == null) return;
    _first = false;
    final hls = url.toLowerCase().contains('.m3u8');
    await _props({
      'stream-lavf-o': hls ? '' : 'reconnect=1,reconnect_streamed=1,reconnect_on_network_error=1,reconnect_delay_max=4',
      'demuxer-lavf-o': hls && live ? 'live_start_index=-3' : (live ? 'probesize=1000000,analyzeduration=1000000' : 'probesize=3000000,analyzeduration=3000000'),
      'cache-secs': live ? '10' : '120',
      'demuxer-readahead-secs': live ? '6' : '60',
      'cache-pause-wait': live ? '2' : '1',
      'cache-pause-initial': 'no',
    });
    await p.open(mk.Media(url, httpHeaders: kStreamHeaders, start: start), play: true);
  }

  @override
  Future<void> play() async => _p?.play();
  @override
  Future<void> pause() async => _p?.pause();
  @override
  Future<void> playOrPause() async => _p?.playOrPause();
  @override
  Future<void> seek(Duration t) async => _p?.seek(t);
  @override
  Future<void> setRate(double r) async => _p?.setRate(r);
  @override
  bool get playing => _p?.state.playing ?? false;
  @override
  bool get supportsTracks => true;

  static bool _real(String id) => id != 'auto' && id != 'no';
  static String _lbl(String? title, String? lang, String id) {
    final l = <String>[if ((title ?? '').isNotEmpty) title!, if ((lang ?? '').isNotEmpty) langAr(lang!)];
    return l.isEmpty ? 'مسار $id' : l.join(' · ');
  }

  @override
  List<EngineTrack> audioTracks() => [
        for (final t in _p?.state.tracks.audio ?? const <mk.AudioTrack>[])
          if (_real(t.id)) EngineTrack(t.id, _lbl(t.title, t.language, t.id), t),
      ];
  @override
  List<EngineTrack> subtitleTracks() => [
        for (final t in _p?.state.tracks.subtitle ?? const <mk.SubtitleTrack>[])
          if (_real(t.id)) EngineTrack(t.id, _lbl(t.title, t.language, t.id), t),
      ];
  @override
  List<EngineTrack> videoTracks() => [
        for (final t in _p?.state.tracks.video ?? const <mk.VideoTrack>[])
          if (_real(t.id)) EngineTrack(t.id, (t.h ?? 0) > 0 ? '${t.h}p' : _lbl(t.title, t.language, t.id), t),
      ];
  @override
  String? get currentAudio => _p?.state.track.audio.id;
  @override
  String? get currentSubtitle => _p?.state.track.subtitle.id;
  @override
  String? get currentVideo => _p?.state.track.video.id;
  @override
  Future<void> selectAudio(EngineTrack t) async => _p?.setAudioTrack(t.raw as mk.AudioTrack);
  @override
  Future<void> selectSubtitle(EngineTrack? t) async => _p?.setSubtitleTrack(t == null ? mk.SubtitleTrack.no() : t.raw as mk.SubtitleTrack);
  @override
  Future<void> selectVideo(EngineTrack? t) async => _p?.setVideoTrack(t == null ? mk.VideoTrack.auto() : t.raw as mk.VideoTrack);

  @override
  Widget view({required BoxFit fit}) {
    final vc = _vc;
    if (vc == null) return const ColoredBox(color: Colors.black);
    return mkv.Video(
      controller: vc,
      controls: mkv.NoVideoControls,
      fit: fit,
      fill: Colors.black,
      wakelock: true,
      pauseUponEnteringBackgroundMode: true,
      subtitleViewConfiguration: mkv.SubtitleViewConfiguration(
        style: T.cairo(s: 22, w: FontWeight.w700, c: Colors.white).copyWith(
            shadows: const [Shadow(blurRadius: 6, color: Colors.black), Shadow(blurRadius: 2, color: Colors.black)]),
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 36),
      ),
    );
  }

  @override
  Future<void> dispose() async {
    for (final s in _subs) { s.cancel(); }
    _subs.clear();
    final p = _p;
    _p = null; _vc = null;
    try { await p?.dispose(); } catch (_) {}
  }
}

String langAr(String l) => switch (l.toLowerCase()) {
      'ara' || 'ar' => 'العربية',
      'eng' || 'en' => 'الإنجليزية',
      'fre' || 'fra' || 'fr' => 'الفرنسية',
      'tur' || 'tr' => 'التركية',
      'spa' || 'es' => 'الإسبانية',
      'ger' || 'deu' || 'de' => 'الألمانية',
      'hin' || 'hi' => 'الهندية',
      'kor' || 'ko' => 'الكورية',
      'jpn' || 'ja' => 'اليابانية',
      'per' || 'fas' || 'fa' => 'الفارسية',
      'kur' || 'ku' => 'الكردية',
      _ => l,
    };
