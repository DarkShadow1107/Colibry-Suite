package com.colibry.phone

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.telecom.Call

class CallActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            if (intent.action == MissedCallReceiver.CLEAR) {
                MissedCallReceiver.clear(context)
                return
            }
            val token = intent.data?.takeIf { it.scheme == "colibry-call" }?.schemeSpecificPart ?: return
            val call = CallManager.callForNotification(token) ?: return
            when (intent.action) {
                "ANSWER_CALL" -> {
                    if (CallManager.getCurrentCall() === call && CallManager.answerCall()) {
                        bringCallScreenToFront(context, call)
                    }
                }
                "DECLINE_CALL" -> {
                    if (call.state == Call.STATE_RINGING) call.reject(false, null)
                }
                "END_CALL" -> {
                    if (call.state != Call.STATE_RINGING && call.state != Call.STATE_DISCONNECTED &&
                        call.state != Call.STATE_DISCONNECTING) call.disconnect()
                }
            }
        } catch (e: Exception) {
            // A stale notification action can arrive after Telecom has
            // already removed the call. Never let that crash the receiver.
            android.util.Log.w("FlutterPhone", "Call notification action failed: ${e.message}")
        }
    }

    private fun bringCallScreenToFront(context: Context, call: Call) {
        try {
            val token = CallManager.notificationToken(call) ?: return
            val number = call.details?.handle?.schemeSpecificPart ?: "Unknown"
            val name = call.details?.callerDisplayName ?: number
            context.startActivity(Intent(context, CallActivity::class.java).apply {
                data = android.net.Uri.fromParts("colibry-call", token, null)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra("incoming_call", false)
                putExtra("caller_number", number)
                putExtra("caller_name", name)
            })
        } catch (_: Exception) {
            // Android may reject a background activity launch. The ongoing
            // notification remains available as the safe fallback.
        }
    }
}
