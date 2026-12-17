package horse.ip.ethergallop

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.widget.Toast
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.ArrayDeque

class MainActivity : FlutterActivity() {
    private val channelName = "horse.ip.ethergallop/ble_permissions"
    private val requestCode = 7421
    private val pendingRequests = ArrayDeque<PendingPermissionRequest>()
    private var activeRequest: PendingPermissionRequest? = null

    private data class PendingPermissionRequest(
        val permissions: Array<String>,
        val complete: (Boolean) -> Unit,
    )

    override fun provideFlutterEngine(context: Context) = TesterService.engine

    override fun shouldDestroyEngineWithHost() = TesterService.engine == null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        TesterService.attach(this, flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                val permissions = when (call.method) {
                    "ensureScanPermission" -> scanPermissions()
                    "ensureConnectPermission" -> connectPermissions()
                    else -> {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                }

                if (permissions.all(::isPermissionGranted)) {
                    result.success(true)
                } else if (!lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED)) {
                    result.success(false)
                } else {
                    pendingRequests.addLast(PendingPermissionRequest(permissions, result::success))
                    startNextRequest()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        TesterService.detach(this, flutterEngine, channelName)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onResume() {
        super.onResume()
        startMonitoring()
    }

    fun startMonitoring() {
        flutterEngine?.let { TesterService.startIfNeeded(this, it) }
    }

    fun requestNotifications() {
        if (Build.VERSION.SDK_INT < 33 || isPermissionGranted(Manifest.permission.POST_NOTIFICATIONS)) return
        val prefs = getPreferences(MODE_PRIVATE)
        if (prefs.getBoolean("askedNotifications", false)) return
        prefs.edit().putBoolean("askedNotifications", true).apply()
        pendingRequests.addLast(PendingPermissionRequest(arrayOf(Manifest.permission.POST_NOTIFICATIONS)) {
            if (!it) Toast.makeText(this, "Enable notifications in Settings to see tester status.", Toast.LENGTH_LONG).show()
        })
        startNextRequest()
    }

    private fun scanPermissions(): Array<String> = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
    } else {
        arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
    }

    private fun connectPermissions(): Array<String> = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        arrayOf(Manifest.permission.BLUETOOTH_CONNECT)
    } else {
        emptyArray()
    }

    private fun isPermissionGranted(permission: String): Boolean =
        ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED

    // Android shows one permission prompt at a time. Check each queued request again after a prompt.
    private fun startNextRequest() {
        if (activeRequest != null || pendingRequests.isEmpty()) return

        val request = pendingRequests.removeFirst()
        val missingPermissions = request.permissions.filterNot(::isPermissionGranted).toTypedArray()
        if (missingPermissions.isEmpty()) {
            request.complete(true)
            startNextRequest()
            return
        }

        activeRequest = request
        requestPermissions(missingPermissions, requestCode)
    }

    @Suppress("DEPRECATION")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != this.requestCode) return

        val request = activeRequest ?: return
        activeRequest = null
        val granted = request.permissions.all(::isPermissionGranted)
        request.complete(granted)
        startNextRequest()
    }
}
