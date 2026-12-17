package com.colibry.island.ui.screens

import android.app.StatusBarManager
import android.content.ComponentName
import android.graphics.drawable.Icon
import android.os.Build
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import com.colibry.island.R
import com.colibry.island.core.tr
import com.colibry.island.data.LauncherVisibility
import com.colibry.island.service.IslandTile
import com.colibry.island.ui.Page
import com.colibry.island.ui.PillAction
import com.colibry.island.ui.SectionHeader
import com.colibry.island.ui.Ui

/** Launcher visibility is deliberately separate from the island's enabled/accessibility state. */
@Composable
fun LauncherScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val state by LauncherVisibility.state.collectAsState()
    rememberOnResume { LauncherVisibility.refresh(context) }
    var requestingTile by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf(false) }

    Page(tr("App icon"), onBack) {
        InfoText(tr("You can hide the icon from the home screen and app drawer. The island keeps working and retains your settings.",
        ))
        SectionHeader(tr("First test how to reopen settings"))
        InfoText(tr("Add the Island tile to Android Quick Settings. Then long-press it: this screen should open. Test the tile again before hiding the icon each time.",
        ))

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (!requestingTile) {
                PillAction(tr("Add or check tile")) {
                    requestingTile = true
                    error = false
                    val manager = context.getSystemService(StatusBarManager::class.java)
                    val requested = runCatching {
                        checkNotNull(manager).requestAddTileService(
                            ComponentName(context, IslandTile::class.java), context.getString(R.string.tile_label),
                            Icon.createWithResource(context, R.drawable.ic_tab_island), context.mainExecutor,
                        ) { result ->
                            requestingTile = false
                            if (result == StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED ||
                                result == StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED
                            ) {
                                LauncherVisibility.onTileAdded(context)
                            } else error = true
                        }
                    }.isSuccess
                    if (!requested) {
                        requestingTile = false
                        error = true
                    }
                }
            } else {
                Text(tr("Waiting for Android…"), color = Ui.Sub)
            }
        } else {
            InfoText(tr("Fully expand Quick Settings, tap Edit, and drag the Island tile into the active tiles.",
            ))
        }
        Text(
            when {
                state.recoveryTested -> tr("Tile recovery tested")
                state.tileAdded -> tr("Tile added. Now long-press it in Quick Settings")
                else -> tr("Android has not confirmed the tile yet")
            },
            color = Ui.Sub,
        )
        if (error) {
            Text(tr("The action could not be completed. The icon remains available; try again.",
            ), color = Ui.Sub)
        }

        TextButton(
            enabled = state.hidden || state.canHide,
            onClick = { error = !LauncherVisibility.setHidden(context, !state.hidden) },
        ) {
            Text(if (state.hidden) tr("Show icon") else tr("Hide icon"))
        }
        InfoText(tr("To restore the icon, long-press the Island tile and tap Show icon. Removing the tile also restores the icon. You can also use Android Settings → Accessibility → Island → service settings (the gear icon).",
        ))
        InfoText(tr("Some launchers refresh icons with a delay. An old pinned shortcut may remain after updating; remove it manually. Android may also show a system App info entry. Menu names and the settings gear depend on your phone. Hiding stays unavailable if the tile does not open this screen.",
        ))
    }
}
