package com.example.finsaathi

import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * MainActivity that bridges native Android events to Flutter through EventChannel.
 * Listens for notification and SMS broadcasts and forwards them to Flutter.
 */
class MainActivity: FlutterActivity() {
    
    companion object {
        private const val TAG = "MainActivity"
        private const val EVENT_CHANNEL = "com.finsaathi.EVENTS"
        private const val METHOD_CHANNEL = "com.finsaathi.METHODS"
    }

    private var eventSink: EventChannel.EventSink? = null
    private var transactionReceiver: BroadcastReceiver? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var smsObserver: SmsContentObserver? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        // Create MethodChannel for checking permissions
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isNotificationListenerEnabled" -> {
                        val isEnabled = isNotificationListenerEnabled()
                        result.success(isEnabled)
                    }
                    "openNotificationListenerSettings" -> {
                        openNotificationListenerSettings()
                        result.success(null)
                    }
                    else -> {
                        result.notImplemented()
                    }
                }
            }
        
        // Create EventChannel for streaming transaction events
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    registerTransactionReceiver()
                    registerSmsObserver()
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    unregisterTransactionReceiver()
                    unregisterSmsObserver()
                }
            })
    }
    
    private fun isNotificationListenerEnabled(): Boolean {
        val enabledListeners = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners"
        )
        val packageName = packageName
        val componentName = ComponentName(packageName, "${packageName}.NotificationListener")
        
        return enabledListeners != null && 
               (enabledListeners.contains(packageName) || 
                enabledListeners.contains(componentName.flattenToString()))
    }
    
    private fun openNotificationListenerSettings() {
        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
        Log.d(TAG, "Opened NotificationListener settings")
    }

    private fun registerTransactionReceiver() {
        if (transactionReceiver != null) {
            return
        }

        transactionReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                when (intent?.action) {
                    NotificationListener.NOTIFICATION_EVENT -> {
                        val data = intent.getStringExtra("data")
                        sendEventToFlutter("notification", data)
                    }
                    SmsReceiver.SMS_EVENT -> {
                        val data = intent.getStringExtra("data")
                        sendEventToFlutter("sms", data)
                    }
                }
            }
        }

        val filter = IntentFilter().apply {
            addAction(NotificationListener.NOTIFICATION_EVENT)
            addAction(SmsReceiver.SMS_EVENT)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(transactionReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(transactionReceiver, filter)
        }

        Log.d(TAG, "Transaction receiver registered")
    }
    
    private fun registerSmsObserver() {
        if (smsObserver != null) {
            return
        }
        
        try {
            smsObserver = SmsContentObserver(this)
            
            // Register for multiple SMS URIs to catch all cases
            val uris = listOf(
                Uri.parse("content://sms/"),
                Uri.parse("content://sms/inbox"),
                Uri.parse("content://mms-sms/")
            )
            
            uris.forEach { uri ->
                contentResolver.registerContentObserver(
                    uri,
                    true,
                    smsObserver!!
                )
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error registering SMS observer: ${e.message}", e)
        }
    }
    
    private fun unregisterSmsObserver() {
        smsObserver?.let {
            try {
                it.stopPolling()  // Stop polling first
                contentResolver.unregisterContentObserver(it)
                smsObserver = null
            } catch (e: Exception) {
                Log.e(TAG, "Error unregistering SMS observer: ${e.message}")
            }
        }
    }

    private fun unregisterTransactionReceiver() {
        transactionReceiver?.let {
            try {
                unregisterReceiver(it)
                transactionReceiver = null
            } catch (e: Exception) {
                Log.e(TAG, "Error unregistering receiver: ${e.message}")
            }
        }
    }

    private fun sendEventToFlutter(type: String, data: String?) {
        if (data == null) {
            return
        }

        // Ensure we're on the main thread for EventSink
        mainHandler.post {
            eventSink?.let { sink ->
                try {
                    val eventData = mapOf(
                        "type" to type,
                        "data" to data
                    )
                    sink.success(eventData)
                } catch (e: Exception) {
                    Log.e(TAG, "Error sending event to Flutter: ${e.message}", e)
                    sink.error("EVENT_ERROR", "Failed to send event: ${e.message}", null)
                }
            }
        }
    }

    override fun onDestroy() {
        unregisterTransactionReceiver()
        unregisterSmsObserver()
        super.onDestroy()
    }
}

