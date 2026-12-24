package com.colibry.ui

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity

/** Separate app-drawer entry that opens the studio without changing the Home role. */
class StudioActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startActivity(
            Intent(this, MainActivity::class.java)
                .putExtra(EXTRA_SHOW_STUDIO, true)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        )
        finish()
    }

    companion object {
        const val EXTRA_SHOW_STUDIO = "com.colibry.ui.SHOW_STUDIO"
    }
}
