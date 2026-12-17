package com.colibry.island.island

import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.vector.ImageVector
import com.colibry.island.core.ProgressInfo
import com.colibry.island.core.StopwatchState
import com.colibry.island.core.TimerState
import com.colibry.island.core.TransferDirection

internal val TimerState.statusIcon: ImageVector
    @Composable get() = when {
        ringing -> Ios.bell
        paused -> Ios.pause
        else -> Ios.timer
    }

internal val StopwatchState.statusIcon: ImageVector
    @Composable get() = if (running) Ios.stopwatch else Ios.pause

internal val ProgressInfo.transferIcon: ImageVector
    @Composable get() = if (transferDetails?.direction == TransferDirection.UP) Ios.arrowUp else Ios.download
