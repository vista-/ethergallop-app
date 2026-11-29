package com.example.ethergallop

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.ArrayDeque

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.ethergallop/ble_permissions"
    private val requestCode = 7421
    private val pendingRequests = ArrayDeque<PendingPermissionRequest>()
    private var activeRequest: PendingPermissionRequest? = null

    private data class PendingPermissionRequest(
        val permissions: Array<String>,
        val result: MethodChannel.Result,
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
                } else {
                    pendingRequests.addLast(PendingPermissionRequest(permissions, result))
                    startNextRequest()
                }
            }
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
            request.result.success(true)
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
        request.result.success(granted)
        startNextRequest()
    }
}
