package com.sapnachat.app

import android.content.Context
import android.hardware.display.DisplayManager
import android.view.Display
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), DisplayManager.DisplayListener {
    private var screen: MethodChannel? = null
    private var sharedDisplay: Int? = null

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
        displays().registerDisplayListener(this, null)
    }

    private fun displays() = getSystemService(Context.DISPLAY_SERVICE) as DisplayManager

    override fun onDestroy() {
        displays().unregisterDisplayListener(this)
        ScreenShareService.stop(this)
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
