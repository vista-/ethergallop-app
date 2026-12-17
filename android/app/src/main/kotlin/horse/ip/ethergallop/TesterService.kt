package horse.ip.ethergallop

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Typeface
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.text.SpannableString
import android.text.style.ForegroundColorSpan
import android.text.style.StyleSpan
import android.util.Log
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.core.graphics.drawable.IconCompat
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
            "ok" -> 0xff30d158
            "failed" -> 0xffff453a
            "idle" -> 0xff888888
            else -> 0xffffd60a
        }.toInt()
        val tint = color(status["light"])
        val logoTint = when (status["link"]) {
            "Offline" -> 0xff888888.toInt()
            "Down", "Disabled" -> 0xffffffff.toInt()
            else -> tint
        }
        // System UI can override the tint with its monochrome status bar color.
        val icon = IconCompat.createWithResource(this, R.drawable.horse).setTint(logoTint)
        val open = PendingIntent.getActivity(this, 0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val link = status["link"] ?: "Checking"
        val offline = link == "Offline"
        val connection = if ("until" in status) "Reconnecting" else "Paused"
        val title = if (offline) connection else null
        val v4 = status["ipv4"].orEmpty()
        val v6 = status["ipv6"].orEmpty()
        val ping4 = status["ping"] ?: "—"
        val ping6 = status["ping6"] ?: "—"
        val summary = "Link $link   Ping IPv4 $ping4   Ping IPv6 $ping6"
        fun card(expanded: Boolean) = RemoteViews(packageName, R.layout.tester_notification).apply {
            fun pill(id: Int, family: String, configured: Boolean) {
                setViewVisibility(id, if (offline) View.GONE else View.VISIBLE)
                setInt(id, "setBackgroundResource",
                    if (configured) R.drawable.configured else R.drawable.unconfigured)
                setContentDescription(id, if (configured) "$family configured" else "$family not configured")
            }
            pill(R.id.ipv4Pill, "IPv4", v4.isNotEmpty())
            pill(R.id.ipv6Pill, "IPv6", v6.isNotEmpty())
            setViewVisibility(R.id.offline, if (offline) View.VISIBLE else View.GONE)
            setTextViewText(R.id.offline, connection)
            fun metric(id: Int, label: String, value: String) {
                val text = SpannableString("$label\n$value")
                text.setSpan(StyleSpan(Typeface.BOLD), label.length + 1, text.length, 0)
                setTextViewText(id, text)
            }
            metric(R.id.link, "Link", link)
            metric(R.id.ping4, "Ping IPv4", ping4)
            metric(R.id.ping6, "Ping IPv6", ping6)
            if (expanded && Build.VERSION.SDK_INT >= 31) {
                setViewLayoutHeight(R.id.metrics, 42f, TypedValue.COMPLEX_UNIT_DIP)
            }
            val result = when (status["light"]) {
                "ok" -> "Passed"
                "failed" -> "Failed"
                else -> "In progress"
            }
            setContentDescription(R.id.link, if (link == "Up") "Link Up, $result" else "Link $link")
            setViewVisibility(R.id.addresses, if (expanded && !offline) View.VISIBLE else View.GONE)
            if (expanded && !offline) {
                val addresses = SpannableString("● IPv4\n${v4.ifEmpty { "—" }}\n● IPv6")
                val second = addresses.lastIndexOf('●')
                addresses.setSpan(ForegroundColorSpan(tint), 0, 1, 0)
                addresses.setSpan(ForegroundColorSpan(color(status["light6"])), second, second + 1, 0)
                setTextViewText(R.id.addressLabels, addresses)
                setTextViewText(R.id.ipv6Address, v6.ifEmpty { "—" })
            }
        }
        val public = NotificationCompat.Builder(this, channel)
            .setSmallIcon(icon).setColor(logoTint).setContentTitle(title).setContentText(summary)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setCustomContentView(card(false)).setContentIntent(open).build()
        val notification = NotificationCompat.Builder(this, channel)
            .setSmallIcon(icon).setColor(logoTint).setContentIntent(open)
            .setContentTitle(title).setContentText(summary)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setCustomContentView(card(false)).setCustomBigContentView(card(true))
            .setShowWhen(false).setOnlyAlertOnce(true).setOngoing(true)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE).setPublicVersion(public).build()
        startForeground(notificationId, notification)
    }
}
