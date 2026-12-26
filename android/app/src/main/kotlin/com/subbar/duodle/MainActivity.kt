package com.subbar.duodle

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        private const val METHOD_CHANNEL = "com.subbar.duodle/live_location"
        private const val EVENT_CHANNEL = "com.subbar.duodle/live_location_events"
        private const val REQ_FOREGROUND = 9101
        private const val REQ_BACKGROUND = 9102
        private const val REQ_NOTIFICATION = 9103
    }

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var notificationRequested = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler(::handleMethodCall)
        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    if (events == null) return
                    LiveLocationService.listener = { payload ->
                        events.success(payload)
                    }
                    events.success(
                        mapOf(
                            "type" to "state",
                            "running" to LiveLocationService.isRunning,
                            "reason" to "sync",
                        ),
                    )
                    LiveLocationService.lastPayload?.let { last ->
                        events.success(last)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    LiveLocationService.listener = null
                }
            },
        )
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getStatus" -> result.success(buildStatus())
            "requestPermissions" -> {
                val requestBackground = call.argument<Boolean>("requestBackground") ?: false
                requestPermissionsFlow(requestBackground, result)
            }
            "openAppSettings" -> {
                val intent = Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", packageName, null),
                ).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(intent)
                result.success(true)
            }
            "startTracking" -> startTracking(call, result)
            "updateAuthToken" -> {
                LiveLocationService.updateAccessToken(call.argument<String>("accessToken"))
                result.success(true)
            }
            "stopTracking" -> {
                val deleteRemote = call.argument<Boolean>("deleteRemote") ?: true
                if (LiveLocationService.isRunning) {
                    val intent = Intent(this, LiveLocationService::class.java).apply {
                        action = LiveLocationService.ACTION_STOP
                        putExtra(LiveLocationService.EXTRA_DELETE_REMOTE, deleteRemote)
                    }
                    startService(intent)
                }
                result.success(true)
            }
            "openInMaps" -> openInMaps(call, result)
            else -> result.notImplemented()
        }
    }

    private fun hasForegroundPermission(): Boolean =
        LiveLocationService.hasForegroundPermission(this)

    private fun hasBackgroundPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return hasForegroundPermission()
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_BACKGROUND_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun isLocationServicesEnabled(): Boolean {
        val manager = getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return false
        return try {
            manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        } catch (_: Exception) {
            false
        }
    }

    private fun buildStatus(): Map<String, Any?> = mapOf(
        "running" to LiveLocationService.isRunning,
        "hasForegroundPermission" to hasForegroundPermission(),
        "hasBackgroundPermission" to hasBackgroundPermission(),
        "hasNotificationPermission" to hasNotificationPermission(),
        "locationServicesEnabled" to isLocationServicesEnabled(),
        "lastLocation" to LiveLocationService.lastPayload,
    )

    private fun requestPermissionsFlow(
        requestBackground: Boolean,
        result: MethodChannel.Result,
    ) {
        if (pendingPermissionResult != null) {
            result.error("PERMISSION_IN_PROGRESS", "Permintaan izin sedang berlangsung.", null)
            return
        }
        // Android 11+ ignores combined foreground + background requests:
        // always request foreground first, then background separately.
        if (!hasForegroundPermission()) {
            val permissions = mutableListOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !hasNotificationPermission()) {
                notificationRequested = true
                permissions.add(Manifest.permission.POST_NOTIFICATIONS)
            }
            pendingPermissionResult = result
            ActivityCompat.requestPermissions(this, permissions.toTypedArray(), REQ_FOREGROUND)
            return
        }
        if (requestBackground &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            !hasBackgroundPermission()
        ) {
            pendingPermissionResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                REQ_BACKGROUND,
            )
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            !hasNotificationPermission() &&
            !notificationRequested
        ) {
            notificationRequested = true
            pendingPermissionResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQ_NOTIFICATION,
            )
            return
        }
        result.success(buildStatus())
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_FOREGROUND ||
            requestCode == REQ_BACKGROUND ||
            requestCode == REQ_NOTIFICATION
        ) {
            val pending = pendingPermissionResult
            pendingPermissionResult = null
            pending?.success(buildStatus())
        }
    }

    private fun startTracking(call: MethodCall, result: MethodChannel.Result) {
        if (!hasForegroundPermission()) {
            result.success(
                mapOf(
                    "ok" to false,
                    "error" to "PERMISSION_DENIED",
                    "message" to "Izin lokasi belum diberikan.",
                ),
            )
            return
        }
        if (!isLocationServicesEnabled()) {
            result.success(
                mapOf(
                    "ok" to false,
                    "error" to "GPS_DISABLED",
                    "message" to "Aktifkan GPS atau layanan lokasi terlebih dahulu.",
                ),
            )
            return
        }
        val intervalMs = (call.argument<Number>("intervalMs")?.toLong() ?: 15_000L)
        val minDistanceMeters = (call.argument<Number>("minDistanceMeters")?.toFloat() ?: 5f)
        val intent = Intent(this, LiveLocationService::class.java).apply {
            action = LiveLocationService.ACTION_START
            putExtra(LiveLocationService.EXTRA_SUPABASE_URL, call.argument<String>("supabaseUrl"))
            putExtra(LiveLocationService.EXTRA_API_KEY, call.argument<String>("apiKey"))
            putExtra(LiveLocationService.EXTRA_ACCESS_TOKEN, call.argument<String>("accessToken"))
            putExtra(LiveLocationService.EXTRA_COUPLE_ID, call.argument<String>("coupleId"))
            putExtra(LiveLocationService.EXTRA_USER_ID, call.argument<String>("userId"))
            putExtra(LiveLocationService.EXTRA_INTERVAL_MS, intervalMs)
            putExtra(LiveLocationService.EXTRA_MIN_DISTANCE_M, minDistanceMeters)
        }
        return try {
            ContextCompat.startForegroundService(this, intent)
            result.success(mapOf("ok" to true))
        } catch (e: Exception) {
            result.success(
                mapOf(
                    "ok" to false,
                    "error" to "START_FAILED",
                    "message" to (e.message ?: "Gagal memulai layanan lokasi."),
                ),
            )
        }
    }

    private fun openInMaps(call: MethodCall, result: MethodChannel.Result) {
        val lat = call.argument<Number>("latitude")?.toDouble()
        val lng = call.argument<Number>("longitude")?.toDouble()
        if (lat == null || lng == null ||
            !lat.isFinite() || !lng.isFinite() ||
            lat < -90.0 || lat > 90.0 ||
            lng < -180.0 || lng > 180.0
        ) {
            result.success(false)
            return
        }
        val label = Uri.encode((call.argument<String>("label") ?: "Lokasi").take(60))
        val geoIntent = Intent(Intent.ACTION_VIEW, Uri.parse("geo:$lat,$lng?q=$lat,$lng($label)"))
        try {
            startActivity(geoIntent)
            result.success(true)
        } catch (_: ActivityNotFoundException) {
            val webIntent = Intent(
                Intent.ACTION_VIEW,
                Uri.parse("https://www.google.com/maps/search/?api=1&query=$lat,$lng"),
            )
            try {
                startActivity(webIntent)
                result.success(true)
            } catch (_: ActivityNotFoundException) {
                result.success(false)
            }
        }
    }
}
