package com.totv.plus

import android.app.PictureInPictureParams
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.Color
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.util.Rational
import android.view.WindowInsets
import android.view.WindowManager
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.graphics.BitmapFactory
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import java.security.MessageDigest

class MainActivity : FlutterActivity() {

    private val CHANNEL     = "totv_secure"
    private val PIP_CHANNEL = "totv_pip"

    // ★ صورة داخل صورة تلقائياً: يفعّلها المشغّل أثناء المشاهدة فقط
    private var autoPip = false

    private var liveEngines: LiveEngines? = null

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        liveEngines?.disposeAll(); liveEngines = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun pipSupported(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
        packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    private fun pipParams(auto: Boolean): PictureInPictureParams? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return null
        return PictureInPictureParams.Builder()
            .setAspectRatio(Rational(16, 9))
            .apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    setAutoEnterEnabled(auto)
                    setSeamlessResizeEnabled(true)
                }
            }.build()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ★ v3.9.8: محرّك البث المباشر المستقل (Media3 مضبوط) — قناة totv/live
        liveEngines?.disposeAll()
        liveEngines = LiveEngines(applicationContext, flutterEngine.renderer, flutterEngine.dartExecutor.binaryMessenger).also { it.attach() }

        // ★ Edge-to-edge — mandatory API 35, good practice from API 21
        WindowCompat.setDecorFitsSystemWindows(window, false)

        // ★ Transparent system bars
        window.statusBarColor     = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT

        // ★ API 26+: dark icons = false (our app is dark theme → light icons)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowInsetsControllerCompat(window, window.decorView).apply {
                isAppearanceLightStatusBars     = false
                isAppearanceLightNavigationBars = false
            }
        }

        // ★ API 30+: hide system bars smoothly for fullscreen video
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.systemBarsBehavior =
                android.view.WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }

        // ── Security Channel ──────────────────────────────────
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSecureFlag" -> {
                        val enable = call.argument<Boolean>("enable") ?: false
                        try {
                            if (enable) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            else        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            result.success(enable)
                        } catch (e: Exception) { result.success(false) }
                    }
                    "checkVpn"          -> result.success(isVpnActive())
                    "getAndroidVersion" -> result.success(Build.VERSION.SDK_INT)
                    // ★ v3.8: قراءة إيصال التحويل على الهاتف (Google ML Kit عبر Play Services — مجاني وبلا إنترنت)
                    //   يعيد النص (الأرقام واللاتيني) + بصمة الملف (sha256) + بصمة الشكل (dHash 64-bit)
                    "receiptScan" -> {
                        val path = call.argument<String>("path") ?: ""
                        receiptScan(path) { m -> runOnUiThread { result.success(m) } }
                    }
                    // ★ v3.9: حفظ الوصل الرسمي كصورة في المعرض (Pictures/TOTV+) — بلا صلاحيات على Android 10+
                    "saveImage" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val name = (call.argument<String>("name") ?: "totv_${System.currentTimeMillis()}").replace(Regex("[^A-Za-z0-9_-]"), "_")
                        if (bytes == null) { result.success("error:empty"); return@setMethodCallHandler }
                        try {
                            val values = android.content.ContentValues().apply {
                                put(android.provider.MediaStore.Images.Media.DISPLAY_NAME, "$name.png")
                                put(android.provider.MediaStore.Images.Media.MIME_TYPE, "image/png")
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                    put(android.provider.MediaStore.Images.Media.RELATIVE_PATH, "Pictures/TOTV+")
                                    put(android.provider.MediaStore.Images.Media.IS_PENDING, 1)
                                }
                            }
                            val uri = contentResolver.insert(android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                            if (uri == null) { result.success("error:insert"); return@setMethodCallHandler }
                            contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                values.clear()
                                values.put(android.provider.MediaStore.Images.Media.IS_PENDING, 0)
                                contentResolver.update(uri, values, null, null)
                            }
                            result.success("ok")
                        } catch (e: Exception) { result.success("error:${e.message}") }
                    }
                    // ★ v3.6.1: تثبيت التحديث المنزَّل داخل التطبيق (زر «تحديث»)
                    "installApk" -> {
                        val path = call.argument<String>("path") ?: ""
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
                                startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                                result.success("permission")
                            } else {
                                val uri = FileProvider.getUriForFile(this, "$packageName.apkprovider", File(path))
                                startActivity(Intent(Intent.ACTION_VIEW)
                                    .setDataAndType(uri, "application/vnd.android.package-archive")
                                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK))
                                result.success("ok")
                            }
                        } catch (e: Exception) { result.success("error:${e.message}") }
                    }
                    else                -> result.notImplemented()
                }
            }

        // ── PiP Channel ──────────────────────────────────────
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PIP_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "enterPiP" -> {
                        if (pipSupported()) {
                            try {
                                enterPictureInPictureMode(pipParams(autoPip)!!)
                                result.success(true)
                            } catch (e: Exception) { result.success(false) }
                        } else result.success(false)
                    }
                    "setAutoPiP" -> {
                        autoPip = call.argument<Boolean>("enable") ?: false
                        if (pipSupported() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            try { setPictureInPictureParams(pipParams(autoPip)!!) } catch (_: Exception) {}
                        }
                        result.success(autoPip)
                    }
                    "isPiPSupported" -> result.success(
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
                    )
                    else -> result.notImplemented()
                }
            }
    }

    // أندرويد 8–11: الدخول التلقائي عند ضغط زر الرئيسية أثناء المشاهدة
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (autoPip && pipSupported() && Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            try { enterPictureInPictureMode(pipParams(true)!!) } catch (_: Exception) {}
        }
    }

    override fun onPictureInPictureModeChanged(isInPiP: Boolean, config: Configuration) {
        super.onPictureInPictureModeChanged(isInPiP, config)
        flutterEngine?.dartExecutor?.binaryMessenger?.let {
            MethodChannel(it, PIP_CHANNEL).invokeMethod("pipStatusChanged", isInPiP)
        }
    }

    private fun receiptScan(path: String, done: (Map<String, Any?>) -> Unit) {
        val out = HashMap<String, Any?>()
        try {
            val f = java.io.File(path)
            val bytes = f.readBytes()
            out["sha"] = MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }
            val opts = BitmapFactory.Options().apply { inSampleSize = 4 }
            val bmp = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
            if (bmp != null) {
                val s9 = android.graphics.Bitmap.createScaledBitmap(bmp, 9, 8, true)
                fun g(px: Int) = (Color.red(px) * 299 + Color.green(px) * 587 + Color.blue(px) * 114) / 1000
                var h = 0L
                var bit = 0
                for (y in 0 until 8) for (x in 0 until 8) {
                    if (g(s9.getPixel(x, y)) > g(s9.getPixel(x + 1, y))) h = h or (1L shl bit)
                    bit++
                }
                out["dhash"] = java.lang.Long.toHexString(h).padStart(16, '0')
            }
            val img = InputImage.fromFilePath(this, android.net.Uri.fromFile(f))
            TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS).process(img)
                .addOnSuccessListener { t -> out["text"] = t.text; done(out) }
                .addOnFailureListener { e -> out["error"] = e.message ?: "ocr"; done(out) }
        } catch (e: Exception) { out["error"] = e.message ?: "ocr"; done(out) }
    }

    private fun isVpnActive(): Boolean = try {
        val cm = getSystemService(CONNECTIVITY_SERVICE) as ConnectivityManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M)
            cm.getNetworkCapabilities(cm.activeNetwork)
                ?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) ?: false
        else
            @Suppress("DEPRECATION")
            java.net.NetworkInterface.getNetworkInterfaces()
                ?.toList()?.any { it.isUp && (it.name.startsWith("tun")
                    || it.name.startsWith("ppp") || it.name.startsWith("tap")) }
                ?: false
    } catch (_: Exception) { false }
}
