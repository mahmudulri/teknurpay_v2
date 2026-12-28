package com.teknurpayapp.woosat

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.FlutterEngineGroup
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Keeps one Flutter engine running the Quick Recharge popup
 * (`quickRechargeMain`), so tapping the widget does not start a new engine
 * each time. The engine is created on first use, or ahead of time when a
 * widget is on the home screen (see [prewarm]), and lives while the app
 * process lives. The app's own engine is not touched.
 */
object QuickRechargeEngine {
    private const val ID = "teknurpay_quick_recharge"
    private const val SYNC_CHANNEL = "teknurpay/quick_recharge_sync"
    private var group: FlutterEngineGroup? = null

    fun obtain(context: Context): FlutterEngine {
        FlutterEngineCache.getInstance().get(ID)?.let { return it }
        val app = context.applicationContext
        // A group engine shares the VM snapshot: lighter and faster to start.
        val engineGroup = group ?: FlutterEngineGroup(app).also { group = it }
        val entrypoint = DartExecutor.DartEntrypoint(
            FlutterInjector.instance().flutterLoader().findAppBundlePath(),
            "quickRechargeMain",
        )
        val engine = engineGroup.createAndRunEngine(app, entrypoint)
        engine.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() {}
            override fun onEngineWillDestroy() {
                FlutterEngineCache.getInstance().remove(ID)
            }
        })
        FlutterEngineCache.getInstance().put(ID, engine)
        return engine
    }

    /**
     * Asks the popup engine (Dart `syncWidgetWithHistory`) to check the order
     * history and update the widget. Works without the popup on screen.
     */
    fun sync(context: Context) {
        val app = context.applicationContext
        val handler = Handler(Looper.getMainLooper())
        handler.post {
            try {
                val fresh = !FlutterEngineCache.getInstance().contains(ID)
                val engine = obtain(app)
                val send = {
                    MethodChannel(engine.dartExecutor.binaryMessenger, SYNC_CHANNEL)
                        .invokeMethod("sync", null)
                }
                // A new engine needs a moment before Dart listens.
                if (fresh) handler.postDelayed({ runCatching { send() } }, 2500) else send()
            } catch (_: Throwable) {
            }
        }
    }

    /** Starts the engine in the background of the main thread; never throws. */
    fun prewarm(context: Context) {
        if (FlutterEngineCache.getInstance().contains(ID)) return
        val app = context.applicationContext
        Handler(Looper.getMainLooper()).post {
            try {
                obtain(app)
            } catch (_: Throwable) {
                // The popup creates it on demand instead.
            }
        }
    }
}
