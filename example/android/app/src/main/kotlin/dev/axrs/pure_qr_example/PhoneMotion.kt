package dev.axrs.pure_qr_example

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.camera2.CameraAccessException
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.os.SystemClock
import io.flutter.plugin.common.EventChannel

/** The time between two reads of the sensor, in microseconds. A shorter time needs a permission. */
private const val READ_PERIOD = 5000

/**
 * Sends the turn of the phone: the time in microseconds since 1970, and the x, y, z and w of the quaternion.
 *
 * The sensor combines the gyroscope and the accelerometer. It does not use the compass, because metal near the phone
 * makes the compass wrong. A phone with no gyroscope sends nothing.
 */
class TurnStream(context: Context) : EventChannel.StreamHandler, SensorEventListener {
    private val manager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var sink: EventChannel.EventSink? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
        val sensor = manager.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR) ?: return
        manager.registerListener(this, sensor, READ_PERIOD)
    }

    override fun onCancel(arguments: Any?) {
        manager.unregisterListener(this)
        sink = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        val age = (SystemClock.elapsedRealtimeNanos() - event.timestamp) / 1000
        val time = System.currentTimeMillis() * 1000 - age
        val turn = FloatArray(4)
        SensorManager.getQuaternionFromVector(turn, event.values)
        val (w, x, y, z) = turn
        sink?.success(doubleArrayOf(time.toDouble(), x.toDouble(), y.toDouble(), z.toDouble(), w.toDouble()))
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit
}

/** Returns the focal length of the back camera as a part of the long side of its sensor, or `null`. */
fun focalOfBackCamera(context: Context): Double? {
    val manager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
    return try {
        manager.cameraIdList
            .map(manager::getCameraCharacteristics)
            .firstOrNull { it.get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_BACK }
            ?.let(::focalOf)
    } catch (_: CameraAccessException) {
        null
    }
}

private fun focalOf(camera: CameraCharacteristics): Double? {
    val focal = camera.get(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)?.firstOrNull() ?: return null
    val size = camera.get(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE) ?: return null
    return focal.toDouble() / maxOf(size.width, size.height)
}
