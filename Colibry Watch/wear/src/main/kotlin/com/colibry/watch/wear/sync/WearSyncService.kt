package com.colibry.watch.wear.sync

import com.colibry.watch.shared.SyncContract
import com.colibry.watch.shared.WatchConfig
import com.colibry.watch.wear.FaceInstaller
import com.google.android.gms.tasks.Task
import com.google.android.gms.tasks.TaskCompletionSource
import com.google.android.gms.wearable.WearableListenerService
import java.io.DataInputStream
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

class WearSyncService : WearableListenerService() {
    override fun onRequest(nodeId: String, path: String, request: ByteArray): Task<ByteArray> {
        val reply = TaskCompletionSource<ByteArray>()
        val app = applicationContext
        scope.launch {
            val result = try {
                if (path != SyncContract.PATH_PACKAGE) {
                    "error:Update Watch on your phone."
                } else {
                    val face = receive(nodeId, request)
                    if (face == null) "next"
                    else FaceInstaller.apply(app, face.config, face.token, face.bytes)
                }
            } catch (_: Exception) {
                "error:Transfer interrupted. Send the face again."
            }
            reply.setResult(result.toByteArray())
        }
        return reply.task
    }

    // The listener service may be recreated between RPCs. Keep at most one
    // partial package in memory and discard it if the phone disconnects.
    private class Transfer(val node: String, val config: WatchConfig, val token: String, size: Int) {
        val bytes = ByteArray(size)
        var offset = 0
    }

    private companion object Inbox {
        val scope = CoroutineScope(Dispatchers.IO)
        var incoming: Transfer? = null
        var expiry: Job? = null

        @Synchronized
        fun receive(node: String, request: ByteArray): Transfer? {
            val input = DataInputStream(request.inputStream())
            val config = requireNotNull(WatchConfig.selection(input.readUTF()))
            val token = input.readUTF()
            val size = input.readInt()
            val start = input.readInt()
            require(token.isNotBlank() && size in 1..SyncContract.MAX_PACKAGE_BYTES)
            require(start in 0 until size && input.available() == minOf(size - start, SyncContract.CHUNK_BYTES))
            val face = if (start == 0) Transfer(node, config, token, size) else requireNotNull(incoming)
            require(face.node == node && face.config == config && face.token == token &&
                face.bytes.size == size && face.offset == start)
            val count = input.available()
            input.readFully(face.bytes, start, count)
            face.offset += count
            expiry?.cancel()
            incoming = null
            if (face.offset == size) return face
            incoming = face
            expiry = scope.launch {
                delay(60_000)
                synchronized(Inbox) { if (incoming === face) incoming = null }
            }
            return null
        }
    }
}
