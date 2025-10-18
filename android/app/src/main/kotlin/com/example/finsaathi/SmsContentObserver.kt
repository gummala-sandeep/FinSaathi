package com.example.finsaathi

import android.content.Context
import android.database.ContentObserver
import android.database.Cursor
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import org.json.JSONObject
import java.util.regex.Pattern

/**
 * ContentObserver that monitors SMS content provider for new messages.
 * Uses both onChange() callbacks and periodic polling for maximum reliability.
 */
class SmsContentObserver(private val context: Context) : ContentObserver(Handler(Looper.getMainLooper())) {

    companion object {
        private const val TAG = "SmsContentObserver"
        private const val SMS_URI = "content://sms/inbox"
        private const val POLL_INTERVAL_MS = 30000L // 30 seconds
        
        // Transaction keywords - consider SMS as transaction if it contains these
        private val TRANSACTION_KEYWORDS = setOf(
            "debited", "credited", "debit", "credit",
            "paid", "payment", "received", "sent",
            "transfer", "transferred", "withdrawal", "deposit",
            "balance", "transaction", "upi", "neft", "imps", "rtgs"
        )

        // Amount patterns to verify it's a financial SMS
        private val AMOUNT_PATTERNS = listOf(
            Pattern.compile("(?i)Rs\\.?\\s*\\d+"),
            Pattern.compile("(?i)INR\\s*\\d+"),
            Pattern.compile("(?i)₹\\s*\\d+")
        )
    }

    private var lastSmsId: Long = -1
    private var pollingHandler: Handler? = null
    private var pollingRunnable: Runnable? = null

    init {
        lastSmsId = getLastSmsId()
        startPolling()
    }

    /**
     * Start periodic polling as fallback mechanism
     */
    fun startPolling() {
        if (pollingHandler != null) {
            return
        }
        
        pollingHandler = Handler(Looper.getMainLooper())
        pollingRunnable = object : Runnable {
            override fun run() {
                checkForNewSms()
                pollingHandler?.postDelayed(this, POLL_INTERVAL_MS)
            }
        }
        pollingHandler?.postDelayed(pollingRunnable!!, POLL_INTERVAL_MS)
    }
    
    /**
     * Stop polling
     */
    fun stopPolling() {
        pollingRunnable?.let { runnable ->
            pollingHandler?.removeCallbacks(runnable)
            pollingHandler = null
            pollingRunnable = null
        }
    }

    override fun onChange(selfChange: Boolean) {
        super.onChange(selfChange)
        checkForNewSms()
    }

    override fun onChange(selfChange: Boolean, uri: Uri?) {
        super.onChange(selfChange, uri)
        checkForNewSms()
    }

    private fun getLastSmsId(): Long {
        var lastId: Long = -1
        try {
            val cursor: Cursor? = context.contentResolver.query(
                Uri.parse(SMS_URI),
                arrayOf("_id"),
                null,
                null,
                "_id DESC LIMIT 1"
            )

            cursor?.use {
                if (it.moveToFirst()) {
                    val idIndex = it.getColumnIndex("_id")
                    if (idIndex >= 0) {
                        lastId = it.getLong(idIndex)
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error getting last SMS ID: ${e.message}", e)
        }
        return lastId
    }

    private fun checkForNewSms() {
        try {
            val cursor: Cursor? = context.contentResolver.query(
                Uri.parse(SMS_URI),
                arrayOf("_id", "address", "body", "date"),
                "_id > ?",
                arrayOf(lastSmsId.toString()),
                "_id DESC"
            )

            cursor?.use {
                while (it.moveToNext()) {
                    val idIndex = it.getColumnIndex("_id")
                    val addressIndex = it.getColumnIndex("address")
                    val bodyIndex = it.getColumnIndex("body")
                    val dateIndex = it.getColumnIndex("date")

                    if (idIndex >= 0 && addressIndex >= 0 && bodyIndex >= 0 && dateIndex >= 0) {
                        val id = it.getLong(idIndex)
                        val address = it.getString(addressIndex) ?: ""
                        val body = it.getString(bodyIndex) ?: ""
                        val date = it.getLong(dateIndex)

                        if (id > lastSmsId) {
                            lastSmsId = id
                        }

                        processSms(address, body, date)
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error checking for new SMS: ${e.message}", e)
        }
    }

    private fun processSms(sender: String, body: String, timestamp: Long) {
        try {
            // Check if SMS contains transaction keywords
            val lowerBody = body.lowercase()
            val hasKeyword = TRANSACTION_KEYWORDS.any { keyword ->
                lowerBody.contains(keyword)
            }
            
            // Check if SMS contains amount pattern
            val hasAmount = AMOUNT_PATTERNS.any { pattern ->
                pattern.matcher(body).find()
            }

            // Consider it a transaction if it has both keyword and amount
            if (hasKeyword && hasAmount) {
                Log.d(TAG, "Transaction SMS detected from $sender")
                
                val transactionData = JSONObject().apply {
                    put("sender", sender)
                    put("body", body)
                    put("timestamp", timestamp)
                    put("type", "sms")
                }

                sendBroadcast(transactionData.toString())
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error processing SMS: ${e.message}", e)
        }
    }

    private fun sendBroadcast(data: String) {
        try {
            val intent = android.content.Intent(SmsReceiver.SMS_EVENT).apply {
                putExtra("data", data)
                setPackage(context.packageName)
            }

            context.sendBroadcast(intent)
        } catch (e: Exception) {
            Log.e(TAG, "Error sending broadcast: ${e.message}", e)
        }
    }
}
