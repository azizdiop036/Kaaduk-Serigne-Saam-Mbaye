package com.kaaduk.serignesaammbaye

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import com.ryanheise.audioservice.AudioService
import com.ryanheise.audioservice.AudioServiceActivity
import com.ryanheise.audioservice.AudioServiceConfig
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// Extends AudioServiceActivity (not FlutterActivity) so audio_service keeps
// sharing its Flutter engine — required by just_audio_background.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setColor" -> {
                        setNotificationColor((call.arguments as Number).toInt())
                        result.success(null)
                    }
                    // Used when notifications are off or the permission was
                    // blocked: the system dialog can't be shown again then.
                    "openNotificationSettings" -> {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                .setData(Uri.fromParts("package", packageName, null))
                        }
                        startActivity(intent)
                        result.success(null)
                    }
                    // Identifies this installation: Android's auto-backup
                    // restores the app's data (and its "already asked"
                    // flag) on a reinstall, but not this date.
                    "firstInstallTime" -> {
                        result.success(packageManager.getPackageInfo(packageName, 0).firstInstallTime)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * audio_service only accepts a notification color at init and exposes no
     * API to change it, so this patches it directly (see
     * lib/core/services/notification_color.dart):
     * - the saved config, which AudioService reloads whenever it starts;
     * - the running service's own config (private field) plus a rebuild of
     *   the visible notification (private updateNotification()), via
     *   reflection — kept from R8 renaming by proguard-rules.pro.
     * Any failure is logged and ignored: this is cosmetic.
     */
    private fun setNotificationColor(color: Int) {
        try {
            AudioServiceConfig(applicationContext).apply {
                notificationColor = color
                save()
            }
            val serviceClass = AudioService::class.java
            val service = serviceClass.getDeclaredField("instance")
                .apply { isAccessible = true }
                .get(null) ?: return
            val config = serviceClass.getDeclaredField("config")
                .apply { isAccessible = true }
                .get(service) as? AudioServiceConfig ?: return
            config.notificationColor = color
            serviceClass.getDeclaredMethod("updateNotification")
                .apply { isAccessible = true }
                .invoke(service)
        } catch (e: Exception) {
            Log.w(TAG, "Could not update notification color", e)
        }
    }

    private companion object {
        const val CHANNEL = "com.kaaduk.serignesaammbaye/notification"
        const val TAG = "NotificationColor"
    }
}
