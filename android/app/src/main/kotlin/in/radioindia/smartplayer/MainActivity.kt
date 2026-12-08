package `in`.radioindia.smartplayer

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "in.radioindia.smartplayer/fm"

        // Android's FM tuner feature flags. Detection is a hint only —
        // there is no universal public API for controlling FM hardware.
        private val FM_FEATURE_FLAGS = listOf(
            "android.hardware.radio",
            "android.hardware.receiver.fm",
        )

        // Known system FM player activities, tried in order.
        private val FM_INTENTS = listOf(
            // Qualcomm/CAF FM app (Nokia, Xiaomi, Motorola, …)
            Intent().setClassName(
                "com.caf.fmradio", "com.caf.fmradio.FMRadio"),
            // AOSP FM radio (older Sony/HTC devices)
            Intent().setClassName(
                "com.android.fmradio", "com.android.fmradio.FmRadioService"),
            // Spirit FM (unmaintained, root-era)
            Intent().setClassName(
                "com.spirit.FM", "com.spirit.FM.ui.main.MainActivity"),
        )
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "detect" -> result.success(detectFm())
                "openSystemFmApp" -> result.success(openSystemFmApp())
                else -> result.notImplemented()
            }
        }
    }

    private fun detectFm(): Map<String, Any> {
        val pm = packageManager
        val features = FM_FEATURE_FLAGS.filter {
            pm.hasSystemFeature(it)
        }
        var systemApp = false
        for (intent in FM_INTENTS) {
            try {
                if (pm.resolveActivity(intent, 0) != null) {
                    systemApp = true
                    break
                }
            } catch (_: Exception) {
            }
        }
        return mapOf("features" to features, "systemApp" to systemApp)
    }

    private fun openSystemFmApp(): Boolean {
        for (intent in FM_INTENTS) {
            try {
                startActivity(intent)
                return true
            } catch (_: Exception) {
            }
        }
        return false
    }
}
