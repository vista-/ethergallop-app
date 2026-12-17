package horse.ip.ethergallop

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.text.SpannableString
import android.text.style.ForegroundColorSpan
import android.util.Log
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

class TesterService : Service() {
    companion object {
        private const val channel = "tester"
        private const val notificationId = 1
        private var host = WeakReference<MainActivity>(null)
        private var service: TesterService? = null
        private var status: Map<String, String> = emptyMap()
        var engine: FlutterEngine? = null
            private set

        fun attach(activity: MainActivity, flutter: FlutterEngine) {
            host = WeakReference(activity)
            val app = activity.applicationContext
            MethodChannel(flutter.dartExecutor.binaryMessenger, "horse.ip.ethergallop/live_status")
                .setMethodCallHandler { call, result ->
                    when (call.method) {
                        "update" -> {
                            status = call.arguments<Map<String, String>>()!!
                            val running = service
                            if (running != null) {
                                running.publish()
                            } else {
                                host.get()?.startMonitoring()
                            }
                        }
                        "stop" -> {
                            status = emptyMap()
                            app.stopService(Intent(app, TesterService::class.java))
                            engine = null
                            if (host.get() == null) {
                                Handler(Looper.getMainLooper()).post { flutter.destroy() }
                            }
                        }
                        else -> return@setMethodCallHandler result.notImplemented()
                    }
                    result.success(null)
                }
        }

        fun startIfNeeded(activity: MainActivity, flutter: FlutterEngine) {
            if (status.isEmpty() || engine != null ||
                !activity.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)) return
            try {
                ContextCompat.startForegroundService(activity, Intent(activity, TesterService::class.java))
                engine = flutter
                activity.requestNotifications()
            } catch (error: RuntimeException) {
                Log.w("EtherGallop", "Background monitoring unavailable", error)
            }
        }

        fun detach(activity: MainActivity, flutter: FlutterEngine, permissions: String) {
            if (host.get() != activity) return
            host.clear()
            // A detached engine can check permission but cannot open a dialog.
            val app = activity.applicationContext
            MethodChannel(flutter.dartExecutor.binaryMessenger, permissions)
                .setMethodCallHandler { call, result ->
                    result.success(call.method == "ensureConnectPermission" &&
                        (Build.VERSION.SDK_INT < 31 || ContextCompat.checkSelfPermission(
                            app, Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED))
                }
        }
    }

    override fun onBind(intent: Intent?) = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        service = this
        if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(
                NotificationChannel(channel, "Tester status", NotificationManager.IMPORTANCE_LOW))
        }
        if (status.isEmpty()) stopSelf() else publish()
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        service = null
        super.onDestroy()
    }

    private fun publish() {
        fun color(value: String?) = when (value) {
            "ok" -> 0xff259457
            "failed" -> 0xffe13932
            "idle" -> 0xff888888
            else -> 0xffffb800
        }.toInt()
        val tint = color(status["light"])
        val logoTint = when (status["link"]) {
            "Offline" -> 0xff888888.toInt()
            "Down", "Disabled" -> 0xffffffff.toInt()
            else -> tint
        }
        val icon = when (status["light"]) {
            "ok" -> R.drawable.horse_ok
            "failed" -> R.drawable.horse_failed
            "idle" -> R.drawable.horse
            else -> R.drawable.horse_waiting
        }
        val open = PendingIntent.getActivity(this, 0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val title = if ("until" in status) "Reconnecting to tester" else "EtherGallop · IPv4"
        val summary = "Link ${status["link"]}   DHCP ${status["dhcp"]}   Ping ${status["ping"]}"
        fun card(expanded: Boolean) = RemoteViews(packageName, R.layout.tester_notification).apply {
            setTextViewText(R.id.heading, title)
            setTextViewText(R.id.metrics, summary)
            setInt(R.id.light, "setColorFilter", logoTint)
            setInt(R.id.card, "setBackgroundResource",
                if (status["light"] == "failed") R.drawable.tester_failure else 0)
            setViewVisibility(R.id.addresses, android.view.View.GONE)
            if (expanded && "until" !in status) {
                val v4 = status["ipv4"].orEmpty().ifEmpty { "—" }
                val v6 = status["ipv6"].orEmpty().ifEmpty { "—" }
                setViewVisibility(R.id.addresses, android.view.View.VISIBLE)
                val addresses = SpannableString("● IPv4\n$v4\n● IPv6")
                val second = addresses.lastIndexOf('●')
                addresses.setSpan(ForegroundColorSpan(tint), 0, 1, 0)
                addresses.setSpan(ForegroundColorSpan(color(status["light6"])), second, second + 1, 0)
                setTextViewText(R.id.addressLabels, addresses)
                setTextViewText(R.id.ipv6Address, v6)
            }
        }
        val public = NotificationCompat.Builder(this, channel)
            .setSmallIcon(icon).setColor(logoTint).setContentTitle(title).setContentText(summary).setContentIntent(open).build()
        val notification = NotificationCompat.Builder(this, channel)
            .setSmallIcon(icon).setColor(logoTint).setContentIntent(open)
            .setContentTitle(title).setContentText(summary)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setCustomContentView(card(false)).setCustomBigContentView(card(true))
            .setShowWhen(false).setOnlyAlertOnce(true).setOngoing(true)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE).setPublicVersion(public).build()
        startForeground(notificationId, notification)
    }
}
