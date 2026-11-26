package com.yusufkaya.agon.pose

import android.graphics.Bitmap
import android.graphics.Matrix
import android.media.MediaMetadataRetriever
import android.os.SystemClock
import android.util.Log
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.pose.PoseDetection
import com.google.mlkit.vision.pose.PoseLandmark
import com.google.mlkit.vision.pose.PoseLandmark.LandmarkType
import com.google.mlkit.vision.pose.accurate.AccuratePoseDetectorOptions
import kotlin.math.max
import kotlin.math.min
import java.util.concurrent.TimeUnit
import kotlin.math.roundToInt

/**
 * Android counterpart of `PoseExtractor` in ios/Runner/AppDelegate.swift.
 *
 * Samples the video at `fps`, runs Google ML Kit pose detection on every frame and returns
 * exactly the map the iOS side returns, so the Dart code (lib/features/analysis/pose/) is
 * shared unchanged:
 *
 *   { fps, width, height, duration, frames: [ { t, people, j: [x, y, conf] × 19 } ] }
 *
 * Differences from Apple Vision (documented in docs/android/02-teknik-tasarim.md):
 *  - ML Kit tracks one person (the most prominent), so `people` is 0 or 1 and the
 *    "crowded clip" check cannot trigger on Android.
 *  - ML Kit has no neck / root joint; they are the shoulder and hip midpoints.
 *  - Confidence is ML Kit's in-frame likelihood (0–1).
 */
object PoseExtractor {
  /** Joint order shared with lib/features/analysis/pose/pose_track.dart (class J). */
  private sealed interface Joint
  private data class Single(@LandmarkType val type: Int) : Joint
  private data class Mid(@LandmarkType val a: Int, @LandmarkType val b: Int) : Joint

  private val joints: List<Joint> = listOf(
    Single(PoseLandmark.NOSE),
    Single(PoseLandmark.LEFT_EYE), Single(PoseLandmark.RIGHT_EYE),
    Single(PoseLandmark.LEFT_EAR), Single(PoseLandmark.RIGHT_EAR),
    Mid(PoseLandmark.LEFT_SHOULDER, PoseLandmark.RIGHT_SHOULDER), // neck
    Single(PoseLandmark.LEFT_SHOULDER), Single(PoseLandmark.RIGHT_SHOULDER),
    Single(PoseLandmark.LEFT_ELBOW), Single(PoseLandmark.RIGHT_ELBOW),
    Single(PoseLandmark.LEFT_WRIST), Single(PoseLandmark.RIGHT_WRIST),
    Mid(PoseLandmark.LEFT_HIP, PoseLandmark.RIGHT_HIP), // root
    Single(PoseLandmark.LEFT_HIP), Single(PoseLandmark.RIGHT_HIP),
    Single(PoseLandmark.LEFT_KNEE), Single(PoseLandmark.RIGHT_KNEE),
    Single(PoseLandmark.LEFT_ANKLE), Single(PoseLandmark.RIGHT_ANKLE),
  )

  private const val MAX_SIDE = 720
  private const val MAX_FRAMES = 600
  private const val MIN_CONFIDENCE = 0.1f
  private const val FRAME_TIMEOUT_S = 15L
  private const val TAG = "AgonPose"

  /** Blocking; call it off the main thread. */
  fun analyze(path: String, fps: Double): Map<String, Any> {
    val detector = PoseDetection.getClient(
      AccuratePoseDetectorOptions.Builder()
        .setDetectorMode(AccuratePoseDetectorOptions.SINGLE_IMAGE_MODE)
        .build(),
    )
    val retriever = MediaMetadataRetriever()
    try {
      retriever.setDataSource(path)
      val durationMs = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()
        ?: throw IllegalArgumentException("no duration: $path")
      val duration = durationMs / 1000.0
      val rotation = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
      val step = 1.0 / max(1.0, min(fps, 30.0))
      val started = SystemClock.elapsedRealtime()
      Log.i(TAG, "start: ${"%.1f".format(duration)} s, rotation $rotation, step ${"%.3f".format(step)}")

      val frames = ArrayList<Map<String, Any>>()
      var width = 0.0
      var height = 0.0
      var t = 0.0
      while (t < duration && frames.size < MAX_FRAMES) {
        val raw = retriever.getFrameAtTime((t * 1_000_000).toLong(), MediaMetadataRetriever.OPTION_CLOSEST)
        if (raw != null) {
          val bitmap = upright(scaled(raw), rotation)
          width = bitmap.width.toDouble()
          height = bitmap.height.toDouble()
          val pose = Tasks.await(detector.process(InputImage.fromBitmap(bitmap, 0)), FRAME_TIMEOUT_S, TimeUnit.SECONDS)
          val frame = HashMap<String, Any>()
          frame["t"] = t
          val landmarks = pose.allPoseLandmarks
          frame["people"] = if (landmarks.isEmpty()) 0 else 1
          if (landmarks.isNotEmpty()) frame["j"] = flatten(pose::getPoseLandmark)
          frames.add(frame)
        }
        if (frames.size % 15 == 0) Log.i(TAG, "frame ${frames.size} t=${"%.1f".format(t)} (${SystemClock.elapsedRealtime() - started} ms)")
        t += step
      }
      Log.i(TAG, "done: ${frames.size} frames, ${frames.count { it.containsKey("j") }} with a person, ${SystemClock.elapsedRealtime() - started} ms")
      return mapOf(
        "fps" to 1 / step,
        "width" to width,
        "height" to height,
        "duration" to duration,
        "frames" to frames,
      )
    } finally {
      retriever.release()
      detector.close()
    }
  }

  /** 19 joints × (x, y, confidence) in pixels, origin top-left; missing joint = 0, 0, 0. */
  private fun flatten(landmark: (Int) -> PoseLandmark?): List<Double> {
    val out = ArrayList<Double>(joints.size * 3)
    for (joint in joints) {
      val point: Triple<Double, Double, Double>? = when (joint) {
        is Single -> landmark(joint.type)?.let {
          Triple(it.position.x.toDouble(), it.position.y.toDouble(), it.inFrameLikelihood.toDouble())
        }
        is Mid -> {
          val a = landmark(joint.a)
          val b = landmark(joint.b)
          if (a == null || b == null) null else Triple(
            (a.position.x + b.position.x) / 2.0,
            (a.position.y + b.position.y) / 2.0,
            min(a.inFrameLikelihood, b.inFrameLikelihood).toDouble(),
          )
        }
      }
      if (point != null && point.third > MIN_CONFIDENCE) {
        out += point.first; out += point.second; out += point.third
      } else {
        out += 0.0; out += 0.0; out += 0.0
      }
    }
    return out
  }

  /** Long side ≤ 720 px, like the iOS generator's maximumSize. */
  private fun scaled(bitmap: Bitmap): Bitmap {
    val longSide = max(bitmap.width, bitmap.height)
    if (longSide <= MAX_SIDE) return bitmap
    val k = MAX_SIDE.toDouble() / longSide
    return Bitmap.createScaledBitmap(bitmap, (bitmap.width * k).roundToInt(), (bitmap.height * k).roundToInt(), true)
  }

  /**
   * Some devices return frames as stored (landscape) and leave the rotation in metadata;
   * phone videos are then sideways. Rotate when the frame is not already upright.
   */
  private fun upright(bitmap: Bitmap, rotation: Int): Bitmap {
    if (rotation % 360 == 0) return bitmap
    val sideways = rotation % 180 != 0
    val alreadyUpright = sideways && bitmap.height >= bitmap.width
    if (alreadyUpright) return bitmap
    val m = Matrix().apply { postRotate(rotation.toFloat()) }
    return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, m, true)
  }
}
