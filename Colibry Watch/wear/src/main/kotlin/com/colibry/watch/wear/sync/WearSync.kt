package com.colibry.watch.wear.sync

import android.content.Context
import com.colibry.watch.shared.SyncContract
import com.colibry.watch.shared.WatchConfig
import com.colibry.watch.wear.WearStatus
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable

/** Small helpers shared by the Wear bridge, the picker and the listener service. */
object WearSync {
    /** Advertises the watch companion so the phone can find it via CapabilityClient. */
    fun advertise(context: Context) {
        runCatching {
            Wearable.getCapabilityClient(context).addLocalCapability(SyncContract.CAPABILITY)
        }
    }

    /** Writes the watch's current face, theme and battery for the phone to read. */
    fun publishStatus(context: Context, config: WatchConfig, ack: Boolean) {
        val request = PutDataMapRequest.create(SyncContract.PATH_STATUS).apply {
            dataMap.putString(SyncContract.KEY_FACE, config.face.key)
            dataMap.putString(SyncContract.KEY_THEME, config.theme.id)
            dataMap.putLong(SyncContract.KEY_REVISION, config.revision)
            dataMap.putBoolean(SyncContract.KEY_ACK, ack)
            dataMap.putLong(SyncContract.KEY_SENT_AT, System.currentTimeMillis())
            dataMap.putInt(SyncContract.KEY_BATTERY, WearStatus.batteryPercent(context))
            dataMap.putString(SyncContract.KEY_VERSION, SyncContract.WEAR_APP_VERSION)
        }
        runCatching {
            Wearable.getDataClient(context).putDataItem(request.asPutDataRequest())
        }
    }
}
