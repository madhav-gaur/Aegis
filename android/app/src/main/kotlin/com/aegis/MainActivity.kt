package com.aegis

import android.Manifest
import android.content.pm.PackageManager
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val smsPermissionRequestCode = 4601
    private var pendingSmsPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "aegis/direct_sms"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> requestSmsPermission(result)
                "hasPermission" -> result.success(
                    checkSelfPermission(Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED
                )
                "sendSms" -> {
                    val recipient = call.argument<String>("to")
                    val message = call.argument<String>("message")
                    if (recipient.isNullOrBlank() || message.isNullOrBlank()) {
                        result.error("invalid_arguments", "Recipient and message are required.", null)
                    } else {
                        sendSms(recipient, message, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun requestSmsPermission(result: MethodChannel.Result) {
        if (checkSelfPermission(Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        if (pendingSmsPermissionResult != null) {
            result.error("permission_request_in_progress", "An SMS permission request is already active.", null)
            return
        }

        pendingSmsPermissionResult = result
        requestPermissions(
            arrayOf(Manifest.permission.SEND_SMS),
            smsPermissionRequestCode
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != smsPermissionRequestCode) return

        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        pendingSmsPermissionResult?.success(granted)
        pendingSmsPermissionResult = null
    }

    private fun sendSms(
        recipient: String,
        message: String,
        result: MethodChannel.Result
    ) {
        if (checkSelfPermission(Manifest.permission.SEND_SMS) != PackageManager.PERMISSION_GRANTED) {
            result.error("permission_denied", "SMS permission has not been granted.", null)
            return
        }
        if (message.length > 160) {
            result.error("message_too_long", "SOS messages must be no longer than 160 characters.", null)
            return
        }

        try {
            val smsManager = getSystemService(SmsManager::class.java)
                ?: throw IllegalStateException("SMS service is unavailable.")
            smsManager.sendTextMessage(recipient, null, message, null, null)
            result.success(true)
        } catch (error: Exception) {
            result.error("sms_send_failed", error.message, null)
        }
    }
}
