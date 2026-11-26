package com.yusufkaya.agon

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import com.yusufkaya.agon.pose.PoseExtractor
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Registers the same platform channels as ios/Runner/AppDelegate.swift:
 *  - agon/pose   → body pose from a video (Google ML Kit here, Apple Vision on iOS)
 *  - agon/device → Battery Saver, used to tone down effects (Low Power Mode on iOS)
 * The iOS-only Liquid Glass view has no Android counterpart; lib/core/widgets/liquid_glass.dart
 * draws a Flutter blur instead.
 */
class MainActivity : FlutterActivity() {
  private val poseWorker = Executors.newSingleThreadExecutor()
  private val main = Handler(Looper.getMainLooper())

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    val messenger = flutterEngine.dartExecutor.binaryMessenger

    MethodChannel(messenger, "agon/pose").setMethodCallHandler { call, result ->
      val path = call.argument<String>("path")
      if (call.method != "analyzeVideo" || path == null) {
        result.notImplemented()
        return@setMethodCallHandler
      }
      val fps = call.argument<Number>("fps")?.toDouble() ?: 15.0
      poseWorker.execute {
        try {
          val track = PoseExtractor.analyze(path, fps)
          main.post { result.success(track) }
        } catch (e: Exception) {
          main.post { result.error("pose_failed", e.message ?: e.toString(), null) }
        }
      }
    }

    MethodChannel(messenger, "agon/device").setMethodCallHandler { call, result ->
      when (call.method) {
        "isLowPowerMode" -> {
          val power = getSystemService(Context.POWER_SERVICE) as PowerManager
          result.success(power.isPowerSaveMode)
        }
        else -> result.notImplemented()
      }
    }
  }

  override fun onDestroy() {
    poseWorker.shutdown()
    super.onDestroy()
  }
}
