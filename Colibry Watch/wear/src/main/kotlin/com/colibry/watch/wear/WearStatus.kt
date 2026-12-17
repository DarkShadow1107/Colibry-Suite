package com.colibry.watch.wear

import android.content.Context
import android.os.BatteryManager

object WearStatus {
    fun batteryPercent(context: Context): Int =
        context.getSystemService(BatteryManager::class.java)
            ?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY) ?: -1
}
