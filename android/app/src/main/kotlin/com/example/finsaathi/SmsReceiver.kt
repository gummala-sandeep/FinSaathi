package com.example.finsaathi

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.telephony.SmsMessage
import android.util.Log
import org.json.JSONObject
import java.util.regex.Pattern

/**
 * BroadcastReceiver that monitors incoming SMS messages from banking services
 * to automatically detect transactions.
 */
class SmsReceiver : BroadcastReceiver() {

    init {
        Log.d(TAG, "🔧 SmsReceiver instantiated")
    }

    companion object {
        private const val TAG = "SmsReceiver"
        const val SMS_EVENT = "com.finsaathi.SMS_EVENT"

        // List of banking SMS sender IDs to monitor
        private val MONITORED_SENDERS = setOf(
            "HDFCBK",       // HDFC Bank
            "SBIINB",       // SBI
            "ICICIB",       // ICICI Bank
            "AXISBK",       // Axis Bank
            "PNBSMS",       // Punjab National Bank
            "BOISMS",       // Bank of India
            "IDBIBK",       // IDBI Bank
            "CITIBK",       // Citi Bank
            "SCBANK",       // Standard Chartered
            "HSBCIN",       // HSBC India
            "KOTAKB",       // Kotak Bank
            "YESBKN",       // Yes Bank
            "INDBKN",       // IndusInd Bank
            "RBISMS",       // RBI
            "PAYTM",        // Paytm
            "PHONEPE",      // PhonePe
            "GPAY",         // Google Pay
            "AMZPAY",       // Amazon Pay
            "BHIMUPI",      // BHIM UPI
            "VMSBNG",       // Bank SMS
            "ATMSMS",       // ATM transactions
            "IMSMS",        // Various banks
            "VM-",          // Promotional IDs often start with VM-
            "VK-",          // Promotional IDs
            "JD-",          // Promotional IDs
            "BP-",          // Bill Payment IDs
            "AD-"           // Advertisement IDs
        )

        // Regex patterns to detect transaction SMS
        private val TRANSACTION_PATTERNS = listOf(
            Pattern.compile("(?i).*(debited|credited|paid|received|sent|transferred).*", Pattern.CASE_INSENSITIVE),
            Pattern.compile("(?i).*Rs\\.?\\s*\\d+.*", Pattern.CASE_INSENSITIVE),
            Pattern.compile("(?i).*INR\\s*\\d+.*", Pattern.CASE_INSENSITIVE),
            Pattern.compile("(?i).*₹\\s*\\d+.*", Pattern.CASE_INSENSITIVE),
            Pattern.compile("(?i).*account.*\\d+.*", Pattern.CASE_INSENSITIVE),
            Pattern.compile("(?i).*(withdrawal|deposit|balance|transaction).*", Pattern.CASE_INSENSITIVE),
            Pattern.compile("(?i).*UPI.*", Pattern.CASE_INSENSITIVE),
            Pattern.compile("(?i).*avail.*bal.*", Pattern.CASE_INSENSITIVE)
        )
    }

    override fun onReceive(context: Context?, intent: Intent?) {
        Log.d(TAG, "📨 === SMS RECEIVED BROADCAST ===")
        Log.d(TAG, "Action: ${intent?.action}")
        Log.d(TAG, "Intent: $intent")
        
        if (intent?.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) {
            Log.w(TAG, "⚠️ Not an SMS_RECEIVED action, ignoring")
            return
        }

        context?.let { ctx ->
            try {
                Log.d(TAG, "📱 Processing SMS messages...")
                val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent)
                Log.d(TAG, "Found ${messages?.size ?: 0} SMS messages")
                
                for (smsMessage in messages) {
                    processSms(ctx, smsMessage)
                }
            } catch (e: Exception) {
                Log.e(TAG, "❌ Error receiving SMS: ${e.message}", e)
            }
        } ?: run {
            Log.e(TAG, "❌ Context is null!")
        }
    }

    private fun processSms(context: Context, smsMessage: SmsMessage) {
        val sender = smsMessage.displayOriginatingAddress ?: ""
        val messageBody = smsMessage.messageBody ?: ""
        val timestamp = smsMessage.timestampMillis

        // DEBUG: Print all SMS details
        Log.d(TAG, "=== SMS DEBUG START ===")
        Log.d(TAG, "Sender: '$sender'")
        Log.d(TAG, "Message Body: '$messageBody'")
        Log.d(TAG, "Timestamp: $timestamp")
        Log.d(TAG, "Originating Address: ${smsMessage.originatingAddress}")
        Log.d(TAG, "Display Address: ${smsMessage.displayOriginatingAddress}")
        Log.d(TAG, "Service Center: ${smsMessage.serviceCenterAddress}")
        Log.d(TAG, "Message Length: ${messageBody.length} chars")
        Log.d(TAG, "=== SMS DEBUG END ===")

        // Check if SMS is from a monitored sender
        if (isMonitoredSender(sender)) {
            Log.d(TAG, "✅ SMS from monitored sender: $sender")

            // Check if SMS contains transaction information
            if (isTransactionSms(messageBody)) {
                Log.d(TAG, "✅ Transaction SMS detected!")

                // Extract transaction details
                val transactionData = extractTransactionData(
                    sender = sender,
                    messageBody = messageBody,
                    timestamp = timestamp
                )

                // Send broadcast to Flutter app
                sendBroadcast(context, transactionData)
            } else {
                Log.d(TAG, "❌ SMS does not contain transaction patterns")
            }
        } else {
            Log.d(TAG, "❌ SMS sender '$sender' not in monitored list")
        }
    }

    private fun isMonitoredSender(sender: String): Boolean {
        val normalizedSender = sender.uppercase().replace("-", "").replace(" ", "")
        
        return MONITORED_SENDERS.any { monitoredSender ->
            normalizedSender.contains(monitoredSender.uppercase())
        }
    }

    private fun isTransactionSms(message: String): Boolean {
        return TRANSACTION_PATTERNS.any { pattern ->
            pattern.matcher(message).find()
        }
    }

    private fun extractTransactionData(
        sender: String,
        messageBody: String,
        timestamp: Long
    ): JSONObject {
        val data = JSONObject()

        try {
            data.put("source", "sms")
            data.put("sender", sender)
            data.put("message", messageBody)
            data.put("timestamp", timestamp)

            // Extract amount
            val amount = extractAmount(messageBody)
            if (amount != null) {
                data.put("amount", amount)
            }

            // Determine transaction type (credit/debit)
            val type = determineTransactionType(messageBody)
            data.put("type", type)

            // Extract account number (last 4 digits)
            val accountNumber = extractAccountNumber(messageBody)
            if (accountNumber != null) {
                data.put("accountNumber", accountNumber)
            }

            // Extract available balance
            val balance = extractBalance(messageBody)
            if (balance != null) {
                data.put("balance", balance)
            }

            // Extract transaction reference
            val reference = extractReference(messageBody)
            if (reference != null) {
                data.put("reference", reference)
            }

            // Extract merchant/payee name
            val merchantName = extractMerchantName(messageBody)
            if (merchantName != null) {
                data.put("merchant", merchantName)
            }

            Log.d(TAG, "Extracted SMS data: $data")
        } catch (e: Exception) {
            Log.e(TAG, "Error extracting SMS data: ${e.message}", e)
        }

        return data
    }

    private fun extractAmount(message: String): Double? {
        // Try different amount patterns
        val patterns = listOf(
            Pattern.compile("(?i)(?:Rs\\.?|INR|₹)\\s*([\\d,]+\\.?\\d*)"),
            Pattern.compile("(?i)(?:amount|amt)(?:\\s*:)?\\s*(?:Rs\\.?|INR|₹)?\\s*([\\d,]+\\.?\\d*)"),
            Pattern.compile("(?i)(?:debited|credited|paid|received).*?(?:Rs\\.?|INR|₹)?\\s*([\\d,]+\\.?\\d*)")
        )

        for (pattern in patterns) {
            val matcher = pattern.matcher(message)
            if (matcher.find()) {
                val amountStr = matcher.group(1)?.replace(",", "")
                return amountStr?.toDoubleOrNull()
            }
        }

        return null
    }

    private fun determineTransactionType(message: String): String {
        val lowerMessage = message.lowercase()

        return when {
            lowerMessage.contains("debited") ||
            lowerMessage.contains("paid") ||
            lowerMessage.contains("sent") ||
            lowerMessage.contains("withdrawn") ||
            lowerMessage.contains("withdrawal") ||
            lowerMessage.contains("purchase") -> "debit"

            lowerMessage.contains("credited") ||
            lowerMessage.contains("received") ||
            lowerMessage.contains("deposit") ||
            lowerMessage.contains("refund") -> "credit"

            else -> "unknown"
        }
    }

    private fun extractAccountNumber(message: String): String? {
        // Extract account number (usually last 4 digits shown as XXXX1234)
        val patterns = listOf(
            Pattern.compile("(?i)a/c\\s*(?:no\\.?)?\\s*[xX*]{2,}(\\d{4})"),
            Pattern.compile("(?i)account\\s*[xX*]{2,}(\\d{4})"),
            Pattern.compile("(?i)[xX*]{4,}(\\d{4})"),
            Pattern.compile("(?i)card\\s*[xX*]{2,}(\\d{4})")
        )

        for (pattern in patterns) {
            val matcher = pattern.matcher(message)
            if (matcher.find()) {
                return matcher.group(1)
            }
        }

        return null
    }

    private fun extractBalance(message: String): Double? {
        // Extract available balance
        val patterns = listOf(
            Pattern.compile("(?i)(?:avail|available)\\s*(?:balance|bal)(?:\\s*:)?\\s*(?:Rs\\.?|INR|₹)?\\s*([\\d,]+\\.?\\d*)"),
            Pattern.compile("(?i)bal(?:ance)?(?:\\s*:)?\\s*(?:Rs\\.?|INR|₹)?\\s*([\\d,]+\\.?\\d*)"),
            Pattern.compile("(?i)(?:total|current)\\s*bal(?:ance)?(?:\\s*:)?\\s*(?:Rs\\.?|INR|₹)?\\s*([\\d,]+\\.?\\d*)")
        )

        for (pattern in patterns) {
            val matcher = pattern.matcher(message)
            if (matcher.find()) {
                val balanceStr = matcher.group(1)?.replace(",", "")
                return balanceStr?.toDoubleOrNull()
            }
        }

        return null
    }

    private fun extractReference(message: String): String? {
        // Extract transaction reference or UPI reference
        val patterns = listOf(
            Pattern.compile("(?i)(?:ref|reference)(?:\\s*no\\.?)?(?:\\s*:)?\\s*([A-Z0-9]{6,})"),
            Pattern.compile("(?i)UPI[/:]?\\s*(\\d{10,})"),
            Pattern.compile("(?i)(?:txn|transaction)(?:\\s*id)?(?:\\s*:)?\\s*([A-Z0-9]{6,})")
        )

        for (pattern in patterns) {
            val matcher = pattern.matcher(message)
            if (matcher.find()) {
                return matcher.group(1)
            }
        }

        return null
    }

    private fun extractMerchantName(message: String): String? {
        // Try to extract merchant/payee name
        val patterns = listOf(
            Pattern.compile("(?i)(?:at|to|from)\\s+([A-Za-z0-9\\s&.-]{3,30})(?:\\s+on|\\s+via|\\s+using|\\.|,|$)"),
            Pattern.compile("(?i)(?:merchant|payee|vendor)(?:\\s*:)?\\s*([A-Za-z0-9\\s&.-]{3,30})(?:\\.|,|$)")
        )

        for (pattern in patterns) {
            val matcher = pattern.matcher(message)
            if (matcher.find()) {
                return matcher.group(1)?.trim()
            }
        }

        return null
    }

    private fun sendBroadcast(context: Context, data: JSONObject) {
        try {
            val intent = Intent(SMS_EVENT).apply {
                putExtra("data", data.toString())
                setPackage(context.packageName)
            }
            context.sendBroadcast(intent)
            Log.d(TAG, "Broadcast sent with data: ${data.toString()}")
        } catch (e: Exception) {
            Log.e(TAG, "Error sending broadcast: ${e.message}", e)
        }
    }
}
