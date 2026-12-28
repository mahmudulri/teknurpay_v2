package com.teknurpayapp.woosat

import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Transparent popup opened from the Quick Recharge home widget.
 *
 * Uses the cached engine from [QuickRechargeEngine] (Dart entry point
 * `quickRechargeMain`), so it opens almost instantly after the first time.
 * Runs in its own task so it never brings the main app forward.
 */
class QuickRechargeActivity : FlutterActivity() {

    private var channel: MethodChannel? = null

    override fun provideFlutterEngine(context: Context): FlutterEngine =
        QuickRechargeEngine.obtain(context)

    // Keep the engine for the next tap.
    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "openApp" -> {
                        packageManager.getLaunchIntentForPackage(packageName)?.let {
                            it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(it)
                        }
                        result.success(true)
                        finishAndRemoveTask()
                    }
                    "close" -> {
                        result.success(true)
                        finishAndRemoveTask()
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onResume() {
        super.onResume()
        // The engine is reused: ask Dart to start a fresh popup.
        channel?.invokeMethod("show", null)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        // The keyboard can only open once the window has focus: ask Dart to
        // focus the number field now, so it opens without a tap.
        if (hasFocus) channel?.invokeMethod("focus", null)
    }

    companion object {
        private const val CHANNEL = "teknurpay/quick_recharge"
    }
}
