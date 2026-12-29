package com.takemyhelp.worker

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

private const val NOTIFICATIONS_REQUEST = 4101

class MainActivity : FlutterActivity() {
    private var answer: MethodChannel.Result? = null

    // Location sharing runs off screen only if its notification can be seen.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        createOfferChannel()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "takemyhelp/notifications")
            .setMethodCallHandler { call, result ->
                if (call.method != "allowed") {
                    result.notImplemented()
                } else if (call.argument<Boolean>("ask") == true && answer == null &&
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                    checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                    PackageManager.PERMISSION_GRANTED
                ) {
                    answer = result
                    requestPermissions(
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                        NOTIFICATIONS_REQUEST,
                    )
                } else {
                    result.success(notificationsOn())
                }
            }
    }

    // High importance, so an offer sounds and shows over the lock screen. It names no customer.
    private fun createOfferChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            "job_offers",
            "Job requests",
            NotificationManager.IMPORTANCE_HIGH,
        )
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != NOTIFICATIONS_REQUEST) return
        answer?.success(notificationsOn())
        answer = null
    }

    private fun notificationsOn() =
        getSystemService(NotificationManager::class.java).areNotificationsEnabled()
}
