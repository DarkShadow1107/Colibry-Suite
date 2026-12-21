package com.colibry.phone

import android.os.Build
import android.telecom.CallEndpoint
import android.telecom.CallEndpointException
import android.telecom.Call
import android.telecom.CallAudioState
import android.telecom.InCallService
import android.telecom.VideoProfile
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

object CallManager {
    private var currentCall: Call? = null
    private val managedCalls = linkedSetOf<Call>()
    private val notificationTokens = mutableMapOf<Call, String>()
    private val callers = mutableMapOf<Call, CallerInfo>()
    private val fullScreenCalls = mutableSetOf<Call>()
    fun caller(call: Call): CallerInfo? = callers[call]
    fun setCaller(call: Call, info: CallerInfo?) {
        if (call !in managedCalls) return
        if (callers[call] == info) return
        if (info == null) callers.remove(call) else callers[call] = info
        if (currentCall === call) onVisibleCallChanged?.invoke()
    }
    fun requestFullScreen(call: Call, enabled: Boolean) {
        if (enabled) fullScreenCalls.add(call) else fullScreenCalls.remove(call)
    }
    fun wantsFullScreen(call: Call): Boolean = call in fullScreenCalls

    var startedLocked = false
    var callWindowFocused = false
        set(value) {
            if (field == value) return
            field = value
            onCallWindowFocus?.invoke()
        }
    var onCallWindowFocus: (() -> Unit)? = null
    var routeChosen = false
    private var speakerActive = false
    fun updateSpeaker(active: Boolean) {
        if (speakerActive == active) return
        speakerActive = active
        notifyAllSinks(mapOf("event" to "audioRoute", "speaker" to active))
    }
    var onEarCoveredChanged: ((Boolean) -> Unit)? = null
    var earCovered = false
        set(value) {
            if (field == value) return
            field = value
            onEarCoveredChanged?.invoke(value)
        }
    var onCallsFinished: (() -> Unit)? = null
    private val eventSinks = mutableListOf<EventChannel.EventSink>()
    private var inCallService: InCallService? = null
    private var endpoints: List<CallEndpoint> = emptyList()
    var onVisibleCallChanged: (() -> Unit)? = null

    fun setInCallService(service: InCallService?) {
        inCallService = service
        if (service == null) endpoints = emptyList()
    }

    fun setAvailableEndpoints(available: List<CallEndpoint>) {
        endpoints = available.toList()
    }
    
    fun setEventSink(sink: EventChannel.EventSink?) {
        if (sink != null) {
            eventSinks.remove(sink)
            eventSinks.add(sink)
            currentCall?.let { call ->
                // New Flutter engines (the dedicated call activity) still need
                // the current Telecom state. Without this snapshot they default
                // to "dialing" until the next callback, or show the wrong screen.
                notifyCallStateChanged(call, call.state)
            }
        }
    }

    fun removeEventSink(sink: EventChannel.EventSink?) {
        if (sink != null) {
            eventSinks.remove(sink)
        }
    }

    fun notifyAllSinks(data: Map<String, Any?>) {
        val deadSinks = mutableListOf<EventChannel.EventSink>()
        for (sink in eventSinks) {
            try {
                sink.success(data)
            } catch (e: Exception) {
                deadSinks.add(sink)
            }
        }
        eventSinks.removeAll(deadSinks)
    }
    
    fun onCallAdded(call: Call) {
        managedCalls.add(call)
        notificationTokens.getOrPut(call) { UUID.randomUUID().toString() }
    }

    fun onStateChanged(call: Call, state: Int) {
        val previous = currentCall
        currentCall = preferredCall()
        val selected = currentCall
        if (selected != null && (selected === call || selected !== previous)) {
            notifyCallStateChanged(selected, selected.state)
            if (selected !== previous) onVisibleCallChanged?.invoke()
        } else if (selected == null && previous === call) {
            notifyCallStateChanged(call, state)
            onVisibleCallChanged?.invoke()
        }
    }

    fun onCallRemoved(call: Call) {
        managedCalls.remove(call)
        callers.remove(call)
        fullScreenCalls.remove(call)
        notificationTokens.remove(call)
        if (currentCall === call) {
            currentCall = preferredCall()
            val next = currentCall
            if (next == null) notifyCallStateChanged(call, Call.STATE_DISCONNECTED)
            else {
                notifyCallStateChanged(next, next.state)
                onVisibleCallChanged?.invoke()
            }
        } else if (currentCall == null && managedCalls.isEmpty()) {
            notifyCallStateChanged(call, Call.STATE_DISCONNECTED)
        }
    }

    private fun preferredCall(): Call? {
        val live = managedCalls.filter { it.state != Call.STATE_DISCONNECTED && it.state != Call.STATE_DISCONNECTING }
        return live.lastOrNull { it.state == Call.STATE_RINGING }
            ?: live.lastOrNull { it.state == Call.STATE_SELECT_PHONE_ACCOUNT || it.state == Call.STATE_DIALING }
            ?: live.lastOrNull { it.state == Call.STATE_ACTIVE }
            ?: live.lastOrNull()
    }

    fun clearCalls() {
        managedCalls.clear()
        callers.clear()
        fullScreenCalls.clear()
        notificationTokens.clear()
        currentCall = null
        routeChosen = false
        callWindowFocused = false
        updateSpeaker(false)
    }
    
    fun getCurrentCall(): Call? = currentCall
    fun notificationToken(call: Call): String? = notificationTokens[call]
    fun callForNotification(token: String): Call? =
        notificationTokens.entries.firstOrNull { it.value == token }?.key

    private fun isLive(call: Call?): Boolean {
        call ?: return false
        return try {
            when (call.state) {
                Call.STATE_DISCONNECTED,
                Call.STATE_DISCONNECTING -> false
                else -> true
            }
        } catch (e: Exception) {
            android.util.Log.w("FlutterPhone", "Unable to read live call state: ${e.message}")
            false
        }
    }

    fun hasLiveCall(): Boolean = isLive(currentCall)

    fun hasAnyLiveCall(): Boolean = managedCalls.any { isLive(it) }
    
    fun answerCall(): Boolean {
        val call = currentCall?.takeIf { it.state == Call.STATE_RINGING } ?: return false
        // Call waiting: hold the conversation that is already active before
        // answering, so the new call never drops the old one.
        managedCalls
            .firstOrNull { it.state == Call.STATE_ACTIVE && it !== call }
            ?.let { active -> runCatching { active.hold() } }
        return runCatching { call.answer(VideoProfile.STATE_AUDIO_ONLY) }.isSuccess
    }
    
    fun rejectCall(): Boolean {
        val call = currentCall?.takeIf { it.state == Call.STATE_RINGING } ?: return false
        return runCatching { call.reject(false, null) }.isSuccess
    }
    
    fun endCall(): Boolean {
        val call = currentCall ?: return false
        if (!hasLiveCall()) return false
        return runCatching { call.disconnect() }.isSuccess
    }
    
    fun toggleMute(muted: Boolean): Boolean {
        val service = inCallService ?: return false
        return runCatching { service.setMuted(muted) }.isSuccess
    }
    
    fun toggleSpeaker(speakerOn: Boolean, initial: Boolean = false): Boolean {
        val service = inCallService ?: return false
        if (!initial) routeChosen = true
        return try {
            if (Build.VERSION.SDK_INT >= 34 && endpoints.isNotEmpty()) {
                val types = if (speakerOn) listOf(CallEndpoint.TYPE_SPEAKER)
                else if (initial) listOf(CallEndpoint.TYPE_WIRED_HEADSET, CallEndpoint.TYPE_EARPIECE)
                else listOf(
                    CallEndpoint.TYPE_BLUETOOTH, CallEndpoint.TYPE_WIRED_HEADSET, CallEndpoint.TYPE_EARPIECE,
                )
                val target = types.firstNotNullOfOrNull { type -> endpoints.firstOrNull { it.endpointType == type } }
                    ?: return false
                service.requestCallEndpointChange(target, service.mainExecutor,
                    object : android.os.OutcomeReceiver<Void, CallEndpointException> {
                        override fun onResult(result: Void?) = Unit
                        override fun onError(error: CallEndpointException) {
                            android.util.Log.w("FlutterPhone", "Telecom rejected audio endpoint change", error)
                        }
                    })
            } else {
                @Suppress("DEPRECATION")
                service.setAudioRoute(if (speakerOn) CallAudioState.ROUTE_SPEAKER else CallAudioState.ROUTE_WIRED_OR_EARPIECE)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    fun setHold(hold: Boolean): Boolean {
        val call = currentCall ?: return false
        if (hold && (call.state != Call.STATE_ACTIVE || !call.details.can(Call.Details.CAPABILITY_HOLD))) return false
        if (!hold && call.state != Call.STATE_HOLDING) return false
        return try {
            if (hold) call.hold() else call.unhold()
            android.util.Log.d("FlutterPhone", "Call hold set to $hold")
            true
        } catch (e: Exception) {
            android.util.Log.e("FlutterPhone", "Error setting hold: ${e.message}")
            false
        }
    }
    
    fun sendDtmf(digit: Char) {
        try {
            val call = currentCall ?: return
            dtmfStop?.let { dtmfHandler.removeCallbacks(it) }
            call.stopDtmfTone()
            call.playDtmfTone(digit)
            dtmfStop = Runnable { try { call.stopDtmfTone() } catch (_: Exception) {} }
            dtmfHandler.postDelayed(dtmfStop!!, 120L)
        } catch (e: Exception) {
            android.util.Log.w("FlutterPhone", "Unable to send DTMF: ${e.message}")
        }
    }
    private val dtmfHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private var dtmfStop: Runnable? = null
    
    private fun notifyCallStateChanged(call: Call, state: Int) {
        val details = try { call.details } catch (e: Exception) {
            android.util.Log.w("FlutterPhone", "Unable to read call details: ${e.message}")
            return
        }
        val handle = details?.handle
        val number = handle?.schemeSpecificPart ?: "Unknown"
        val stateString = getStateString(state)
        
        val stateInfo = mapOf(
            "event" to "stateChanged",
            "number" to number,
            "state" to stateString,
            "callId" to notificationTokens[call],
            "connectedAt" to details?.connectTimeMillis,
            "speaker" to speakerActive,
        )
        
        notifyAllSinks(stateInfo)
        
    }
    
    private fun getStateString(state: Int): String {
        return when (state) {
            Call.STATE_NEW -> "new"
            Call.STATE_DIALING -> "dialing"
            Call.STATE_RINGING -> "ringing"
            Call.STATE_HOLDING -> "holding"
            Call.STATE_ACTIVE -> "active"
            Call.STATE_DISCONNECTED -> "disconnected"
            Call.STATE_CONNECTING -> "connecting"
            Call.STATE_DISCONNECTING -> "disconnecting"
            Call.STATE_SELECT_PHONE_ACCOUNT -> "selectAccount"
            Call.STATE_PULLING_CALL -> "pulling"
            else -> "unknown"
        }
    }
}
