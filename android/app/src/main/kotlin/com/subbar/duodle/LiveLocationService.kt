package com.subbar.duodle

import android.Manifest
import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Foreground Service for opt-in real-time location sharing (F18 / BR-07 / FR-33).
 *
 * Security invariant: auth tokens, room identifiers, and coordinates are kept
 * strictly in memory and never persisted to SharedPreferences or files.
 */
class LiveLocationService : Service(), LocationListener {

    companion object {
        const val ACTION_START = "com.subbar.duodle.action.START_LIVE_LOCATION"
        const val ACTION_STOP = "com.subbar.duodle.action.STOP_LIVE_LOCATION"

        const val EXTRA_SUPABASE_URL = "supabase_url"
        const val EXTRA_API_KEY = "api_key"
        const val EXTRA_ACCESS_TOKEN = "access_token"
        const val EXTRA_COUPLE_ID = "couple_id"
        const val EXTRA_USER_ID = "user_id"
        const val EXTRA_INTERVAL_MS = "interval_ms"
        const val EXTRA_MIN_DISTANCE_M = "min_distance_m"
        const val EXTRA_DELETE_REMOTE = "delete_remote"

        private const val CHANNEL_ID = "duodle_live_location"
        private const val NOTIFICATION_ID = 4812
        private const val MIN_INTERVAL_MS = 5_000L
        private const val MAX_INTERVAL_MS = 60_000L
        private const val MAX_DISTANCE_M = 200f
        private const val MAX_LAST_KNOWN_AGE_MS = 120_000L
        private const val HTTP_TIMEOUT_MS = 5_000

        @Volatile
        var isRunning: Boolean = false
            private set

        @Volatile
        var lastPayload: Map<String, Any?>? = null
            private set

        @Volatile
        var listener: ((Map<String, Any?>) -> Unit)? = null

        @Volatile
        private var currentAccessToken: String? = null

        fun updateAccessToken(token: String?) {
            currentAccessToken = token?.takeIf { it.isNotBlank() }
        }

        fun hasForegroundPermission(context: Context): Boolean {
            val fine = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.ACCESS_FINE_LOCATION,
            ) == PackageManager.PERMISSION_GRANTED
            val coarse = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            ) == PackageManager.PERMISSION_GRANTED
            return fine || coarse
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val networkExecutor = Executors.newSingleThreadExecutor()
    private val stopping = AtomicBoolean(false)

    private var locationManager: LocationManager? = null
    private var supabaseUrl: String? = null
    private var apiKey: String? = null
    private var coupleId: String? = null
    private var userId: String? = null
    private var intervalMs: Long = 15_000L
    private var minDistanceMeters: Float = 5f
    private var lastUploadAtMs: Long = 0L

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                val deleteRemote = intent.getBooleanExtra(EXTRA_DELETE_REMOTE, false)
                stopTracking(reason = "stopped", deleteRemote = deleteRemote)
                return START_NOT_STICKY
            }
            ACTION_START -> {
                if (!hasForegroundPermission(this)) {
                    emit(
                        mapOf(
                            "type" to "error",
                            "code" to "PERMISSION_DENIED",
                            "message" to "Izin lokasi belum diberikan.",
                        ),
                    )
                    stopSelf()
                    return START_NOT_STICKY
                }
                stopping.set(false)
                supabaseUrl = intent.getStringExtra(EXTRA_SUPABASE_URL)?.trimEnd('/')
                apiKey = intent.getStringExtra(EXTRA_API_KEY)
                updateAccessToken(intent.getStringExtra(EXTRA_ACCESS_TOKEN))
                coupleId = intent.getStringExtra(EXTRA_COUPLE_ID)
                userId = intent.getStringExtra(EXTRA_USER_ID)
                intervalMs = intent.getLongExtra(EXTRA_INTERVAL_MS, 15_000L)
                    .coerceIn(MIN_INTERVAL_MS, MAX_INTERVAL_MS)
                minDistanceMeters = intent.getFloatExtra(EXTRA_MIN_DISTANCE_M, 5f)
                    .coerceIn(0f, MAX_DISTANCE_M)

                ensureChannel()
                val notification = buildNotification()
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        startForeground(
                            NOTIFICATION_ID,
                            notification,
                            ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION,
                        )
                    } else {
                        startForeground(NOTIFICATION_ID, notification)
                    }
                } catch (_: SecurityException) {
                    emit(
                        mapOf(
                            "type" to "error",
                            "code" to "PERMISSION_DENIED",
                            "message" to "Android menolak layanan lokasi latar belakang.",
                        ),
                    )
                    stopSelf()
                    return START_NOT_STICKY
                }

                isRunning = true
                lastUploadAtMs = 0L
                emit(mapOf("type" to "state", "running" to true, "reason" to "started"))
                startLocationUpdates()
                return START_NOT_STICKY
            }
            else -> {
                stopSelf()
                return START_NOT_STICKY
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun startLocationUpdates() {
        val manager = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (manager == null) {
            emit(
                mapOf(
                    "type" to "error",
                    "code" to "UNAVAILABLE",
                    "message" to "Layanan lokasi tidak tersedia di perangkat ini.",
                ),
            )
            stopTracking(reason = "unavailable", deleteRemote = false)
            return
        }
        locationManager = manager
        try {
            manager.removeUpdates(this)
        } catch (_: Exception) {
            // Ignore cleanup errors when restarting updates.
        }

        val providers = listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)
        var registered = 0
        var freshest: Location? = null
        val now = System.currentTimeMillis()
        for (provider in providers) {
            val enabled = try {
                manager.isProviderEnabled(provider)
            } catch (_: Exception) {
                false
            }
            if (!enabled) continue
            try {
                manager.requestLocationUpdates(
                    provider,
                    intervalMs,
                    minDistanceMeters,
                    this,
                    Looper.getMainLooper(),
                )
                registered++
                val known = manager.getLastKnownLocation(provider)
                if (known != null && now - known.time <= MAX_LAST_KNOWN_AGE_MS) {
                    if (freshest == null || known.time > freshest.time) {
                        freshest = known
                    }
                }
            } catch (_: SecurityException) {
                // Handled below if no provider succeeded.
            } catch (_: IllegalArgumentException) {
                // Provider unavailable on this device/emulator.
            }
        }

        if (registered == 0) {
            emit(
                mapOf(
                    "type" to "error",
                    "code" to "GPS_DISABLED",
                    "message" to "Aktifkan GPS atau layanan lokasi terlebih dahulu.",
                ),
            )
            stopTracking(reason = "gps_disabled", deleteRemote = false)
            return
        }

        if (freshest != null) {
            onLocationChanged(freshest)
        }
    }

    override fun onLocationChanged(location: Location) {
        if (!isRunning || stopping.get()) return
        if (!location.latitude.isFinite() ||
            !location.longitude.isFinite() ||
            location.latitude !in -90.0..90.0 ||
            location.longitude !in -180.0..180.0
        ) {
            return
        }
        val timestamp = formatUtcIso(if (location.time > 0) location.time else System.currentTimeMillis())
        val payload = hashMapOf<String, Any?>(
            "type" to "location",
            "latitude" to location.latitude,
            "longitude" to location.longitude,
            "accuracyMeters" to if (location.hasAccuracy()) location.accuracy.toDouble().takeIf { it.isFinite() && it >= 0.0 } else null,
            "heading" to if (location.hasBearing()) location.bearing.toDouble().takeIf { it.isFinite() && it in 0.0..360.0 } else null,
            "speedMps" to if (location.hasSpeed()) location.speed.toDouble().takeIf { it.isFinite() && it >= 0.0 } else null,
            "updatedAt" to timestamp,
        )
        lastPayload = payload
        emit(payload)

        val now = System.currentTimeMillis()
        val throttleMs = maxOf(intervalMs / 2L, 3_000L)
        if (now - lastUploadAtMs >= throttleMs) {
            lastUploadAtMs = now
            uploadLocation(payload)
        }
    }

    override fun onProviderEnabled(provider: String) {}

    override fun onProviderDisabled(provider: String) {
        val manager = locationManager ?: return
        val anyEnabled = try {
            manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        } catch (_: Exception) {
            false
        }
        if (!anyEnabled && isRunning) {
            emit(
                mapOf(
                    "type" to "error",
                    "code" to "GPS_DISABLED",
                    "message" to "Layanan lokasi perangkat dinonaktifkan.",
                ),
            )
        }
    }

    @Deprecated("Required for older Android API levels")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

    private fun uploadLocation(payload: Map<String, Any?>) {
        val baseUrl = supabaseUrl
        val key = apiKey
        val token = currentAccessToken
        val room = coupleId
        val uid = userId
        if (baseUrl.isNullOrBlank() ||
            key.isNullOrBlank() ||
            token.isNullOrBlank() ||
            room.isNullOrBlank() ||
            uid.isNullOrBlank()
        ) {
            return
        }
        if (networkExecutor.isShutdown) return

        networkExecutor.execute {
            var connection: HttpURLConnection? = null
            try {
                val body = JSONObject().apply {
                    put("couple_id", room)
                    put("user_id", uid)
                    put("latitude", payload["latitude"])
                    put("longitude", payload["longitude"])
                    put("accuracy_meters", payload["accuracyMeters"] ?: JSONObject.NULL)
                    put("heading", payload["heading"] ?: JSONObject.NULL)
                    put("speed_mps", payload["speedMps"] ?: JSONObject.NULL)
                    put("is_sharing", true)
                    put("updated_at", payload["updatedAt"])
                }.toString()
                val url = URL("$baseUrl/rest/v1/live_locations?on_conflict=couple_id,user_id")
                connection = (url.openConnection() as HttpURLConnection).apply {
                    requestMethod = "POST"
                    connectTimeout = HTTP_TIMEOUT_MS
                    readTimeout = HTTP_TIMEOUT_MS
                    doOutput = true
                    setRequestProperty("apikey", key)
                    setRequestProperty("Authorization", "Bearer $token")
                    setRequestProperty("Content-Type", "application/json")
                    setRequestProperty("Prefer", "resolution=merge-duplicates,return=minimal")
                }
                connection.outputStream.use { out ->
                    out.write(body.toByteArray(Charsets.UTF_8))
                }
                val code = connection.responseCode
                if (code == HttpURLConnection.HTTP_UNAUTHORIZED || code == HttpURLConnection.HTTP_FORBIDDEN) {
                    mainHandler.post {
                        if (isRunning && !stopping.get()) {
                            stopTracking(reason = "auth_revoked", deleteRemote = false)
                        }
                    }
                }
            } catch (_: Exception) {
                // Transient network failures retry on the next location update.
            } finally {
                connection?.disconnect()
            }
        }
    }

    private fun deleteRemoteLocation() {
        val baseUrl = supabaseUrl
        val key = apiKey
        val token = currentAccessToken
        val room = coupleId
        val uid = userId
        if (baseUrl.isNullOrBlank() ||
            key.isNullOrBlank() ||
            token.isNullOrBlank() ||
            room.isNullOrBlank() ||
            uid.isNullOrBlank()
        ) {
            return
        }
        if (networkExecutor.isShutdown) return
        networkExecutor.execute {
            var connection: HttpURLConnection? = null
            try {
                val encodedRoom = Uri.encode(room)
                val encodedUid = Uri.encode(uid)
                val url = URL("$baseUrl/rest/v1/live_locations?couple_id=eq.$encodedRoom&user_id=eq.$encodedUid")
                connection = (url.openConnection() as HttpURLConnection).apply {
                    requestMethod = "DELETE"
                    connectTimeout = HTTP_TIMEOUT_MS
                    readTimeout = HTTP_TIMEOUT_MS
                    setRequestProperty("apikey", key)
                    setRequestProperty("Authorization", "Bearer $token")
                }
                connection.responseCode
            } catch (_: Exception) {
                // Best-effort remote cleanup; Flutter also clears when active.
            } finally {
                connection?.disconnect()
            }
        }
    }

    private fun stopTracking(reason: String, deleteRemote: Boolean) {
        if (!stopping.compareAndSet(false, true)) return
        try {
            locationManager?.removeUpdates(this)
        } catch (_: Exception) {
            // Ignore cleanup failure.
        }
        isRunning = false
        lastPayload = null
        if (deleteRemote) {
            deleteRemoteLocation()
        }
        currentAccessToken = null
        emit(mapOf("type" to "state", "running" to false, "reason" to reason))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Lokasi langsung",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Aktif selama kamu membagikan lokasi real-time ke pasangan."
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun buildNotification(): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val immutableFlag = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE
        } else {
            0
        }
        val openPending = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag,
        )
        val stopIntent = Intent(this, LiveLocationService::class.java).apply {
            action = ACTION_STOP
            putExtra(EXTRA_DELETE_REMOTE, true)
        }
        val stopPending = PendingIntent.getService(
            this,
            1,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag,
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Berbagi lokasi langsung")
            .setContentText("Lokasi dibagikan ke pasanganmu di latar belakang.")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_LOCATION_SHARING)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(openPending)
            .addAction(0, "Hentikan", stopPending)
            .build()
    }

    private fun emit(event: Map<String, Any?>) {
        mainHandler.post {
            listener?.invoke(event)
        }
    }

    private fun formatUtcIso(millis: Long): String {
        val formatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US)
        formatter.timeZone = TimeZone.getTimeZone("UTC")
        return formatter.format(Date(millis))
    }

    override fun onDestroy() {
        try {
            locationManager?.removeUpdates(this)
        } catch (_: Exception) {
            // Ignore cleanup failure.
        }
        isRunning = false
        currentAccessToken = null
        networkExecutor.shutdown()
        super.onDestroy()
    }
}
