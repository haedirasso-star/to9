package com.totv.plus

import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.Surface
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.PlaybackException
import androidx.media3.common.Timeline
import androidx.media3.common.Player
import androidx.media3.common.VideoSize
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.datasource.cronet.CronetDataSource
import org.chromium.net.CronetEngine
import org.chromium.net.CronetProvider
import java.io.File
import java.util.concurrent.Executors
import androidx.media3.datasource.HttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.DecoderReuseEvaluation
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.analytics.AnalyticsListener
import androidx.media3.exoplayer.hls.HlsMediaSource
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.exoplayer.source.MediaSource
import androidx.media3.exoplayer.trackselection.AdaptiveTrackSelection
import androidx.media3.exoplayer.trackselection.DefaultTrackSelector
import androidx.media3.exoplayer.upstream.DefaultBandwidthMeter
import androidx.media3.exoplayer.upstream.DefaultLoadErrorHandlingPolicy
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry

/**
 * 🔴 محرّك البث المباشر (منفصل تماماً عن مشغّل الأفلام والمسلسلات)
 * ExoPlayer (Media3) مضبوط مثل يوتيوب:
 *  • مخزن 15–50 ث مع بدء سريع (1.2 ث) ⇐ فتح فوري ومقاومة لتذبذب الشبكة
 *  • هدف التأخير عن الحافة ≈ 10 ث مع تصحيح سرعة خفيف (0.97–1.03) بلا قفزات
 *  • تكيّف هادئ للجودة: يرتفع ببطء (بعد 12 ث ثابتة) ويهبط مبكراً قبل نفاد المخزن
 *  • يتذكّر سرعة نت المشاهد بين الجلسات ⇐ يبدأ مباشرة بالجودة المناسبة
 *  • لا إعادة وصل قاسية: الأخطاء العابرة تُعاد بصمت داخل المحرّك نفسه،
 *    والتأخر عن نافذة البث ⇐ رجوع للحافة فوراً بلا إعادة تحميل
 */
@OptIn(UnstableApi::class)
class LiveEngines(
    private val ctx: Context,
    private val textures: TextureRegistry,
    private val messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val players = HashMap<Long, LivePlayer>()
    private val prefs: SharedPreferences = ctx.getSharedPreferences("totv_live_engine", Context.MODE_PRIVATE)

    fun attach() {
        MethodChannel(messenger, "totv/live").setMethodCallHandler(this)
        // تجهيز Cronet من خدمات Google مسبقاً (HTTP/3 · QUIC مثل يوتيوب) — بلا انتظار
        try { com.google.android.gms.net.CronetProviderInstaller.installProvider(ctx) } catch (_: Throwable) {}
    }

    fun disposeAll() { players.values.forEach { it.release() }; players.clear() }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "create" -> {
                    val entry = textures.createSurfaceTexture()
                    val p = LivePlayer(ctx, entry, messenger, prefs,
                        preview = call.argument<Boolean>("preview") == true)
                    players[entry.id()] = p
                    result.success(entry.id())
                }
                else -> {
                    val id = (call.argument<Number>("id"))?.toLong()
                    val p = id?.let { players[it] }
                    if (p == null) { result.success(null); return }
                    when (call.method) {
                        "open" -> { p.open(call.argument<String>("url") ?: "", call.argument<Boolean>("hls") != false); result.success(null) }
                        "play" -> { p.player.play(); result.success(null) }
                        "pause" -> { p.player.pause(); result.success(null) }
                        "volume" -> { p.player.volume = (call.argument<Number>("v") ?: 1).toFloat(); result.success(null) }
                        "live" -> { p.goLive(); result.success(null) }
                        "maxHeight" -> { p.maxHeight((call.argument<Number>("h") ?: 0).toInt()); result.success(null) }
                        "preview" -> { p.setPreview(call.argument<Boolean>("on") == true); result.success(null) }
                        "stats" -> result.success(p.stats())
                        "dispose" -> { players.remove(id)?.release(); result.success(null) }
                        else -> result.notImplemented()
                    }
                }
            }
        } catch (e: Throwable) {
            result.error("live", e.message, null)
        }
    }
}

@OptIn(UnstableApi::class)
private object LiveNet {
    @Volatile private var engine: CronetEngine? = null
    @Volatile private var tried = 0L
    private val pool = Executors.newFixedThreadPool(3)
    const val UA = "TOTV+ Live/3.9.8 (Android)"

    fun cronet(ctx: Context): CronetEngine? {
        engine?.let { return it }
        val now = System.currentTimeMillis()
        if (now - tried < 30_000) return null
        tried = now
        return try {
            val p = CronetProvider.getAllProviders(ctx).firstOrNull {
                it.isEnabled && it.name != CronetProvider.PROVIDER_NAME_FALLBACK
            } ?: return null
            val b = p.createBuilder()
                .enableHttp2(true)
                .enableQuic(true)
                .enableBrotli(true)
                .setUserAgent(UA)
            try {
                val dir = File(ctx.cacheDir, "live_net").apply { mkdirs() }
                b.setStoragePath(dir.absolutePath)
                b.enableHttpCache(CronetEngine.Builder.HTTP_CACHE_DISK_NO_HTTP, 512 * 1024)
            } catch (_: Throwable) {}
            b.build().also { engine = it }
        } catch (_: Throwable) { null }
    }

    fun factory(ctx: Context): androidx.media3.datasource.DataSource.Factory {
        val c = cronet(ctx)
        if (c != null) return CronetDataSource.Factory(c, pool)
            .setUserAgent(UA)
            .setConnectionTimeoutMs(6_000)
            .setReadTimeoutMs(8_000)
        return DefaultHttpDataSource.Factory()
            .setUserAgent(UA)
            .setConnectTimeoutMs(6_000)
            .setReadTimeoutMs(8_000)
            .setAllowCrossProtocolRedirects(true)
    }

    fun kind(ctx: Context): String = if (engine != null) "QUIC/HTTP3" else "HTTP"
}

@OptIn(UnstableApi::class)
class LivePlayer(
    ctx: Context,
    private val entry: TextureRegistry.SurfaceTextureEntry,
    messenger: BinaryMessenger,
    private val prefs: SharedPreferences,
    private var preview: Boolean,
) {
    private val main = Handler(Looper.getMainLooper())
    private val events = EventChannel(messenger, "totv/live/events/${entry.id()}")
    private var sink: EventChannel.EventSink? = null
    private val pending = ArrayList<Map<String, Any?>>()
    private val surface = Surface(entry.surfaceTexture())
    private var released = false
    private var retries = 0
    private var url = ""
    private var hls = true
    private var userMaxH = 0
    private var height = 0
    private var bitrate = 0
    // ★ v3.9.8: بدء التشغيل ~12 ث خلف آخر مقطع (مقاطع جاهزة ⇐ يبدأ فوراً) = مخزن 10–12 ث
    //   Cloudflare لا تضع توقيت البث (PROGRAM-DATE-TIME) ⇐ لا يُطبَّق targetOffset ⇐ نقفز بأنفسنا
    private val behindMs = 12_000L
    private var edgeSeek = true
    private val win = Timeline.Window()

    // سرعة نت المشاهد المحفوظة (افتراضياً 2.5 ميغابت ⇐ يبدأ بـ 480/720 بدل 240)
    private val meter = DefaultBandwidthMeter.Builder(ctx)
        .setInitialBitrateEstimate(prefs.getLong("bw", 1_500_000L).coerceIn(400_000L, 2_000_000L))   // بداية متوسطة ⇐ فتح أسرع
        .setResetOnNetworkTypeChange(false)
        .build()

    private val selector = DefaultTrackSelector(ctx, AdaptiveTrackSelection.Factory(
        9_000,    // ارتفاع الجودة فقط بعد 9 ث مخزّنة (ثبات حقيقي)
        5_000,    // الهبوط فقط إن قلّ المخزن عن 5 ث (خطر حقيقي) — لا تذبذب
        25_000,   // لا يُحذف شيء من المخزن عند تغيير الجودة
        0.7f,     // يستخدم 70٪ فقط من سرعة النت المقدّرة (هامش أمان)
    ))

    private val load = DefaultLoadControl.Builder()
        .setBufferDurationsMs(16_000, 50_000, 2_000, 4_000)
        .setPrioritizeTimeOverSizeThresholds(true)
        .setBackBuffer(0, false)
        .build()

    // ★ الشبكة: Cronet (HTTP/3 عبر QUIC + HTTP/2) — نفس تقنية يوتيوب، تتحمّل فقدان الحزم
    //   والشبكات المتذبذبة أفضل بكثير من HTTP/1.1 · وإن لم تتوفر خدمات Google ⇐ HTTP العادي
    //   مهلات قصيرة: الطلب المعلّق يُعاد بسرعة بدل تجميد الصورة 12 ث
    private val http: androidx.media3.datasource.DataSource.Factory = LiveNet.factory(ctx)
    private val netKind = LiveNet.kind(ctx)

    // إعادة محاولة صامتة لكل مقطع/قائمة متعثّر قبل اعتباره خطأ
    private val retryPolicy = DefaultLoadErrorHandlingPolicy(8)

    val player: ExoPlayer = ExoPlayer.Builder(ctx)
        .setBandwidthMeter(meter)
        .setTrackSelector(selector)
        .setLoadControl(load)
        .setMediaSourceFactory(DefaultMediaSourceFactory(ctx).setDataSourceFactory(http).setLoadErrorHandlingPolicy(retryPolicy))
        .setHandleAudioBecomingNoisy(true)
        .build()

    init {
        events.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(args: Any?, s: EventChannel.EventSink?) {
                sink = s
                pending.forEach { s?.success(it) }
                pending.clear()
            }
            override fun onCancel(args: Any?) { sink = null }
        })
        player.setVideoSurface(surface)
        player.setAudioAttributes(androidx.media3.common.AudioAttributes.Builder()
            .setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MOVIE).build(), !preview)
        player.playWhenReady = true
        applyCaps()
        player.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(state: Int) {
                if (state == Player.STATE_READY) { retries = 0 }
                emitState()
            }
            override fun onIsPlayingChanged(isPlaying: Boolean) { emitState() }
            override fun onRenderedFirstFrame() { emit(mapOf("e" to "first")) }
            override fun onVideoSizeChanged(v: VideoSize) {
                if (v.width > 0 && v.height > 0) {
                    entry.surfaceTexture().setDefaultBufferSize(v.width, v.height)
                    emit(mapOf("e" to "size", "w" to v.width, "h" to v.height,
                        "r" to v.pixelWidthHeightRatio.toDouble()))
                }
            }
            override fun onPlayerError(error: PlaybackException) { onError(error) }
            override fun onTimelineChanged(timeline: Timeline, reason: Int) { seekBehindEdge() }
        })
        player.addAnalyticsListener(object : AnalyticsListener {
            override fun onVideoInputFormatChanged(t: AnalyticsListener.EventTime, f: Format, r: DecoderReuseEvaluation?) {
                height = f.height; bitrate = f.bitrate
                emit(mapOf("e" to "q", "h" to f.height, "br" to f.bitrate))
            }
        })
    }

    fun open(u: String, isHls: Boolean) {
        url = u; hls = isHls; retries = 0
        prepare()
    }

    private fun prepare() {
        if (released || url.isEmpty()) return
        val item = MediaItem.Builder()
            .setUri(Uri.parse(url))
            .apply { if (hls) setMimeType(MimeTypes.APPLICATION_M3U8) }
            .setLiveConfiguration(MediaItem.LiveConfiguration.Builder()
                .setTargetOffsetMs(13_000)
                .setMinOffsetMs(8_000)
                .setMaxOffsetMs(30_000)
                .setMinPlaybackSpeed(0.97f)
                .setMaxPlaybackSpeed(1.03f)
                .build())
            .build()
        if (hls) {
            val src: MediaSource = HlsMediaSource.Factory(http)
                .setAllowChunklessPreparation(true)
                .setLoadErrorHandlingPolicy(retryPolicy)
                .createMediaSource(item)
            player.setMediaSource(src)
        } else {
            player.setMediaItem(item)
        }
        edgeSeek = true
        player.prepare()
        player.playWhenReady = true
    }

    /** يضع التشغيل ~12 ث خلف آخر مقطع متوفر (مرة عند كل فتح/رجوع للمباشر) */
    private fun seekBehindEdge() {
        if (!edgeSeek || released) return
        val tl = player.currentTimeline
        if (tl.isEmpty) return
        tl.getWindow(player.currentMediaItemIndex, win)
        if (!win.isLive() || win.durationMs == C.TIME_UNSET || win.durationMs <= 0) return
        edgeSeek = false
        player.seekTo(maxOf(0L, win.durationMs - behindMs))
    }

    private fun edgeDistance(): Long {
        val tl = player.currentTimeline
        if (tl.isEmpty) return -1
        tl.getWindow(player.currentMediaItemIndex, win)
        if (win.durationMs == C.TIME_UNSET) return -1
        return maxOf(0L, win.durationMs - player.currentPosition)
    }

    /** الرجوع إلى حافة البث بلا إعادة تحميل */
    fun goLive() {
        if (released) return
        if (player.playbackState == Player.STATE_IDLE) { prepare(); return }
        if (player.isCurrentMediaItemLive) { edgeSeek = true; seekBehindEdge() }
        player.play()
    }

    fun maxHeight(h: Int) { userMaxH = h; applyCaps() }

    fun setPreview(on: Boolean) {
        preview = on
        player.setAudioAttributes(player.audioAttributes, !on)
        applyCaps()
    }

    /** المعاينة: 360p كحد أقصى · الكامل: تلقائي أو حد يختاره المشاهد */
    private fun applyCaps() {
        val b = selector.buildUponParameters()
        val cap = when { preview -> 360; userMaxH > 0 -> userMaxH; else -> 0 }
        if (cap > 0) b.setMaxVideoSize(Int.MAX_VALUE, cap) else b.clearVideoSizeConstraints()
        b.setForceHighestSupportedBitrate(false)
        selector.setParameters(b.build())
    }

    private fun onError(e: PlaybackException) {
        if (released) return
        // تأخّر عن نافذة البث (توقف طويل/خلفية) ⇐ إلى الحافة مباشرة
        if (e.errorCode == PlaybackException.ERROR_CODE_BEHIND_LIVE_WINDOW) {
            player.seekToDefaultPosition(); edgeSeek = true; player.prepare(); return
        }
        var c: Throwable? = e.cause
        var code = 0
        while (c != null) {
            if (c is HttpDataSource.InvalidResponseCodeException) { code = c.responseCode; break }
            c = c.cause
        }
        val auth = code == 401 || code == 403
        retries++
        val fatal = auth || retries > 6
        emit(mapOf("e" to "err", "code" to e.errorCode, "http" to code, "auth" to auth, "fatal" to fatal,
            "msg" to (e.message ?: "")))
        if (fatal) return
        // إعادة محاولة صامتة متدرّجة (1، 2، 4، 6، 8 ث) دون تفكيك المشغّل
        val delay = minOf(8_000L, if (retries <= 1) 1_000L else (retries - 1) * 2_000L)
        main.postDelayed({ if (!released) { player.prepare(); player.play() } }, delay)
    }

    private fun emitState() {
        emit(mapOf("e" to "state",
            "buf" to (player.playbackState == Player.STATE_BUFFERING),
            "ready" to (player.playbackState == Player.STATE_READY),
            "play" to player.isPlaying,
            "ended" to (player.playbackState == Player.STATE_ENDED)))
    }

    private fun emit(m: Map<String, Any?>) {
        if (released) return
        val s = sink
        if (s == null) { if (pending.size < 20) pending.add(m) } else s.success(m)
    }

    fun stats(): Map<String, Any?> = mapOf(
        "h" to height, "br" to bitrate, "bw" to meter.bitrateEstimate,
        "buf" to player.totalBufferedDuration,
        "off" to edgeDistance(),
        "speed" to player.playbackParameters.speed.toDouble(),
        "pos" to player.currentPosition,
        "net" to netKind,
    )

    fun release() {
        if (released) return
        try { prefs.edit().putLong("bw", meter.bitrateEstimate).apply() } catch (_: Throwable) {}
        released = true
        main.removeCallbacksAndMessages(null)
        events.setStreamHandler(null)
        sink = null
        try { player.release() } catch (_: Throwable) {}
        try { surface.release() } catch (_: Throwable) {}
        try { entry.release() } catch (_: Throwable) {}
    }
}
