package com.sapnachat.app

import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.hardware.display.DisplayManager
import android.os.Build
import android.os.Bundle
import android.view.Display
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), DisplayManager.DisplayListener {
    private var screen: MethodChannel? = null
    private var sharedDisplay: Int? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        showCall(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        showCall(intent)
        super.onNewIntent(intent)
    }

    /** A ringing call opens above the lock screen and wakes the phone. */
    private fun showCall(intent: Intent?) {
        val payload = intent?.getStringExtra("payload") ?: return
        if (payload.contains("\"call_id\"")) setAboveLock(true)
    }

    private fun setAboveLock(isAbove: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(isAbove)
            setTurnScreenOn(isAbove)
            return
        }
        @Suppress("DEPRECATION")
        val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
            WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
        if (isAbove) window.addFlags(flags) else window.clearFlags(flags)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "screen_share")
        screen = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> try {
                    ScreenShareService.start(this) { error ->
                        if (error == null) {
                            result.success(null)
                        } else {
                            result.error("screen", error.javaClass.simpleName, null)
                        }
                    }
                } catch (error: Exception) {
                    result.error("screen", error.javaClass.simpleName, null)
                }
                "stop" -> {
                    ScreenShareService.stop(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calls")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "begin" -> CallService.start(this)
                        "end" -> CallService.stop(this)
                        "hideBehindLock" -> {
                            val guard = getSystemService(Context.KEYGUARD_SERVICE)
                            val isLocked = (guard as KeyguardManager).isKeyguardLocked
                            setAboveLock(false)
                            return@setMethodCallHandler result.success(isLocked)
                        }
                        else -> return@setMethodCallHandler result.notImplemented()
                    }
                    result.success(null)
                } catch (error: Exception) {
                    result.error("calls", error.javaClass.simpleName, null)
                }
            }
        displays().registerDisplayListener(this, null)
    }

    private fun displays() = getSystemService(Context.DISPLAY_SERVICE) as DisplayManager

    override fun onDestroy() {
        displays().unregisterDisplayListener(this)
        ScreenShareService.stop(this)
        CallService.stop(this)
        super.onDestroy()
    }

    // The call library does not say when Android ends the sharing, for example
    // from the status bar. The picture it takes is a display with this name.
    override fun onDisplayAdded(id: Int) {
        if (displays().getDisplay(id)?.name == "WebRTC_ScreenCapture") sharedDisplay = id
    }

    override fun onDisplayChanged(id: Int) {
        if (displays().getDisplay(id)?.state == Display.STATE_OFF) ended(id)
    }

    override fun onDisplayRemoved(id: Int) = ended(id)

    private fun ended(id: Int) {
        if (id != sharedDisplay) return
        sharedDisplay = null
        screen?.invokeMethod("ended", null)
    }
}
