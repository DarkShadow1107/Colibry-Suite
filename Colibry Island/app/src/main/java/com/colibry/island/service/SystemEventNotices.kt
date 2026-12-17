package com.colibry.island.service

import android.content.Context
import android.media.AudioManager
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import com.colibry.island.R
import com.colibry.island.core.AlarmInfo
import com.colibry.island.core.Notice
import com.colibry.island.core.NoticeStyle
import com.colibry.island.core.Tints
import com.colibry.island.core.tr
import com.colibry.island.island.Ios

internal const val LOW_BATTERY_THRESHOLD = 5

/** Shared presentation for received system events and their local examples. */
internal class SystemEventNotices(private val context: Context) {
    private fun icon(id: Int) = Ios.load(context, id)
    private fun onOff(on: Boolean) = if (on) tr("On") else tr("Off")
    private fun connected(on: Boolean) = if (on) tr("Connected") else tr("Disconnected")

    fun wifi(on: Boolean) = Notice(
        "Wi-Fi", if (on) tr("Connected") else tr("Disconnected"),
        icon(R.drawable.ios_wifi), if (on) Tints.Blue else Tints.Gray,
    )

    fun usb(on: Boolean, name: String? = null) = Notice(
        name ?: tr("USB device"), connected(on),
        icon(R.drawable.ios_hardware_chip), if (on) Tints.Teal else Tints.Gray,
    )

    fun headset(on: Boolean, name: String? = null, level: Int? = null) = Notice(
        name ?: tr("Headphones"),
        icon = icon(R.drawable.ios_headset),
        tint = if (on) Tints.Green else Tints.Gray,
        ring = HeadsetBatteryTracker.ring(level).takeIf { on },
        caption = connected(on),
    )

    fun unplugged(level: Int) = Notice(
        tr("Unplugged"), if (level >= 0) "$level%" else null,
        icon(R.drawable.ios_battery_full), Tints.Orange, battery = level.takeIf { it >= 0 },
    )

    fun lowBattery(level: Int) = Notice(
        tr("Low Battery"), "$level%", icon(R.drawable.ios_battery_dead), Tints.Red, battery = level,
    )

    fun airplane(on: Boolean) = Notice(
        tr("Airplane Mode"), onOff(on), icon(R.drawable.ios_airplane), if (on) Tints.Orange else Tints.Gray,
    )

    fun doNotDisturb(on: Boolean) = Notice(
        tr("Do Not Disturb"), onOff(on), icon(R.drawable.ios_moon), if (on) Tints.Purple else Tints.Gray,
    )

    fun brightness(auto: Boolean) = Notice(
        tr("Brightness"), if (auto) tr("Auto") else tr("Manual"),
        icon(if (auto) R.drawable.ios_sunny else R.drawable.ios_contrast), Tints.Yellow,
    )

    fun ringer(mode: Int): Notice? = when (mode) {
        AudioManager.RINGER_MODE_NORMAL -> Notice("", tr("Ring"), icon(R.drawable.ios_notifications),
            Color.White, style = NoticeStyle.PILL)
        AudioManager.RINGER_MODE_VIBRATE -> Notice("", tr("Vibrate"), icon(R.drawable.ios_phone_portrait),
            Tints.Purple, style = NoticeStyle.PILL)
        AudioManager.RINGER_MODE_SILENT -> Notice("", tr("Silent"), icon(R.drawable.ios_notifications_off),
            Tints.Red, style = NoticeStyle.PILL)
        else -> null
    }

    fun unlocked() = Notice("", null, icon(R.drawable.ios_lock_open), Color.White, style = NoticeStyle.PILL)

    fun alarm(next: AlarmInfo) = Notice(
        title = tr("Alarm"),
        icon = icon(R.drawable.ios_alarm),
        tint = Tints.Orange,
        style = NoticeStyle.ALARM,
        alarm = next,
        extraMs = 2_000,
    )

    fun paid(amount: String, caption: String? = null, appIcon: ImageBitmap? = null) = Notice(
        title = tr("Paid"),
        state = amount.ifBlank { null },
        icon = icon(R.drawable.ios_checkmark_circle),
        tint = Tints.Green,
        caption = caption,
        style = NoticeStyle.PAY_DONE,
        appIcon = appIcon,
        extraMs = 900,
    )
}
