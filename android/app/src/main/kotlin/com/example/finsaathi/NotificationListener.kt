package com.example.finsaathi

import android.content.Intent
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import org.json.JSONObject

/**
 * NotificationListenerService that monitors notifications from UPI apps
 * and banking apps to automatically detect transactions.
 * 
 * Clean version - Only prints received messages
 */
class NotificationListener : NotificationListenerService() {

    companion object {
        private const val TAG = "NotificationListener"
        const val NOTIFICATION_EVENT = "com.finsaathi.NOTIFICATION_EVENT"
        
        // List of UPI and banking app package names to monitor
        private val MONITORED_APPS = setOf(
            "com.phonepe.app",                  // PhonePe
            "net.one97.paytm",                  // Paytm
            "com.google.android.apps.nbu.paisa.user", // Google Pay
            "in.org.npci.upiapp",              // BHIM UPI
            "com.amazon.mobile.shopping",       // Amazon Pay
            "in.amazon.mShop.android.shopping", // Amazon
            "com.whatsapp",                     // WhatsApp Pay
            "com.freecharge.android",           // FreeCharge
            "com.mobikwik_new",                 // MobiKwik
            "com.csam.icici.bank.imobile",     // ICICI Bank
            "com.axis.mobile",                  // Axis Bank
            "com.sbi.lotusintouch",            // SBI
            "com.snapwork.hdfc",               // HDFC Bank
            "com.infrasofttech.CentralBank",   // Central Bank
            "com.infrasoft.uboi",              // UBI
            "com.truecaller",                  // Truecaller (SMS/Transaction notifications)
            "com.google.android.apps.messaging", // Google Messages (SMS)
            "com.android.messaging"            // Default Android Messages
        )

        // Transaction keywords
        private val TRANSACTION_KEYWORDS = setOf(
            "debited", "credited", "debit", "credit",
            "paid", "payment", "received", "sent",
            "transfer", "transferred", "withdrawal", "deposit",
            "balance", "transaction", "upi", "successful"
        )
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        super.onNotificationPosted(sbn)
        
        sbn?.let { notification ->
            val packageName = notification.packageName
            
            // Debug: Print ALL notifications from Messages app
            if (packageName == "com.google.android.apps.messaging" || packageName == "com.android.messaging") {
                println("🔔 Notification received from Messages app: $packageName")
            }
            
            // Check if notification is from a monitored app
            if (MONITORED_APPS.contains(packageName)) {
                processNotification(notification)
            }
        }
    }

    private fun processNotification(sbn: StatusBarNotification) {
        try {
            val notification = sbn.notification
            val extras = notification.extras
            
            // Extract notification content
            val title = extras.getCharSequence("android.title")?.toString() ?: ""
            val text = extras.getCharSequence("android.text")?.toString() ?: ""
            val bigText = extras.getCharSequence("android.bigText")?.toString() ?: text
            
            // Use bigText if available, otherwise use text
            val message = if (bigText.isNotEmpty() && bigText != text) bigText else text
            
            // Debug: Print all Messages app notifications
            if (sbn.packageName == "com.google.android.apps.messaging" || sbn.packageName == "com.android.messaging") {
                println("📩 Messages App Notification:")
                println("   Title: $title")
                println("   Message: $message")
                println("   Has transaction keyword: ${hasTransactionKeyword(message)}")
                println("")
            }
            
            // Only process if message contains transaction keywords
            if (hasTransactionKeyword(message)) {
                // Print transaction detected
                println("✅ TRANSACTION DETECTED:")
                println("   From: ${sbn.packageName}")
                println("   Title: $title")
                println("   Message: $message")
                println("")
                
                // Extract and send transaction data
                val transactionData = extractTransactionData(
                    title = title,
                    text = message,
                    packageName = sbn.packageName,
                    timestamp = sbn.postTime
                )
                
                sendBroadcast(transactionData)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error: ${e.message}")
        }
    }

    private fun hasTransactionKeyword(text: String): Boolean {
        val lowerText = text.lowercase()
        return TRANSACTION_KEYWORDS.any { keyword ->
            lowerText.contains(keyword)
        }
    }

    private fun extractTransactionData(
        title: String,
        text: String,
        packageName: String,
        timestamp: Long
    ): JSONObject {
        val data = JSONObject()
        
        try {
            data.put("source", "notification")
            data.put("app", packageName)
            data.put("title", title)
            data.put("text", text)
            data.put("timestamp", timestamp)
            
            // Extract amount
            val amount = extractAmount(text)
            if (amount != null) {
                data.put("amount", amount)
            }
            
            // Determine transaction type
            val type = determineTransactionType(text)
            data.put("type", type)
            
            // Extract UPI reference if available
            val upiRef = extractUpiReference(text)
            if (upiRef != null) {
                data.put("upiReference", upiRef)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error extracting data: ${e.message}")
        }
        
        return data
    }

    private fun extractAmount(text: String): Double? {
        val patterns = listOf(
            Regex("₹\\s*([\\d,]+\\.?\\d*)"),
            Regex("Rs\\.?\\s*([\\d,]+\\.?\\d*)"),
            Regex("INR\\s*([\\d,]+\\.?\\d*)")
        )
        
        for (pattern in patterns) {
            val match = pattern.find(text)
            if (match != null) {
                val amountStr = match.groupValues[1].replace(",", "")
                return amountStr.toDoubleOrNull()
            }
        }
        
        return null
    }

    private fun determineTransactionType(text: String): String {
        val lowerText = text.lowercase()
        
        return when {
            lowerText.contains("paid") || 
            lowerText.contains("debited") || 
            lowerText.contains("sent") -> "debit"
            
            lowerText.contains("received") || 
            lowerText.contains("credited") -> "credit"
            
            else -> "unknown"
        }
    }

    private fun extractUpiReference(text: String): String? {
        val pattern = Regex("(?i)UPI[/:]?\\s*(\\d+)")
        val match = pattern.find(text)
        return match?.groupValues?.get(1)
    }

    private fun sendBroadcast(data: JSONObject) {
        try {
            val intent = Intent(NOTIFICATION_EVENT).apply {
                putExtra("data", data.toString())
                setPackage(packageName)
            }
            sendBroadcast(intent)
        } catch (e: Exception) {
            Log.e(TAG, "Error sending broadcast: ${e.message}")
        }
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification?) {
        super.onNotificationRemoved(sbn)
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
    }
}
