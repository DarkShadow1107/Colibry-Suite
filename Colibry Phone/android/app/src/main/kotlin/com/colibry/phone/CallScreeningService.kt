package com.colibry.phone

import android.content.Context
import android.telecom.CallScreeningService
import android.telecom.Call.Details
import android.util.Log
import org.json.JSONArray

class CallScreeningService : CallScreeningService() {
    override fun onScreenCall(callDetails: Details) {
        val number = callDetails.handle?.schemeSpecificPart
        if (number == null || number == "Unknown") {
            respondToCall(callDetails, CallResponse.Builder().setDisallowCall(false).build())
            return
        }

        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val blockedNumbers = getBlockedNumbers(prefs)
        val normalizedNumber = number.filter { it.isDigit() || it == '+' }

        val isBlocked = blockedNumbers.any { blocked ->
            val cleanBlocked = blocked.filter { it.isDigit() || it == '+' }
            cleanBlocked == normalizedNumber ||
            (normalizedNumber.length >= 10 && cleanBlocked.length >= 10 && normalizedNumber.takeLast(10) == cleanBlocked.takeLast(10))
        }

        if (isBlocked) {
            Log.d("FlutterPhone", "CallScreening: Blocking call from $number")
            respondToCall(callDetails, CallResponse.Builder()
                .setDisallowCall(true)
                .setRejectCall(true)
                .setSkipCallLog(false)
                .build())
        } else {
            respondToCall(callDetails, CallResponse.Builder().setDisallowCall(false).build())
        }
    }

    private fun getBlockedNumbers(prefs: android.content.SharedPreferences): List<String> {
        // Flutter stores string lists as JSON-encoded strings
        val raw = prefs.getString("flutter.blocked_numbers", null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { arr.getString(it) }
        } catch (e: Exception) {
            Log.e("FlutterPhone", "Error parsing blocked numbers: ${e.message}")
            emptyList()
        }
    }
}
