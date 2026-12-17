package com.colibry.files.wear

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.AbsListView
import android.widget.BaseAdapter
import android.widget.LinearLayout
import android.widget.TextView
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** One-line file rows sized for a round Wear OS screen. */
class FileAdapter(private val context: Context) : BaseAdapter() {
    var accent: Int = Ui.ACCENT
    var items: List<File> = emptyList()
        set(value) {
            field = value
            notifyDataSetChanged()
        }

    override fun getCount(): Int = items.size

    override fun getItem(position: Int): File = items[position]

    override fun getItemId(position: Int): Long = items[position].absolutePath.hashCode().toLong()

    override fun getView(position: Int, convertView: View?, parent: ViewGroup?): View {
        val row = (convertView as? LinearLayout) ?: buildRow()
        val holder = row.tag as RowHolder
        val file = items[position]
        val badge = Ui.badgeFor(file)
        val badgeColor = if (file.isDirectory) accent else badge.color
        holder.badge.text = badge.label
        holder.badge.setTextColor(badgeColor)
        holder.badge.background = Ui.rounded(
            Ui.alpha(badgeColor, 0x24),
            Ui.dp(context, 11).toFloat(),
            Ui.alpha(badgeColor, 0x66),
        )
        holder.name.text = file.name
        holder.meta.text = if (file.isDirectory) {
            "Folder"
        } else {
            "${Ui.formatSize(file.length())} · ${DATE.format(Date(file.lastModified()))}"
        }
        return row
    }

    private fun buildRow(): LinearLayout {
        val density = context.resources.displayMetrics.density
        val badge = TextView(context).apply {
            gravity = Gravity.CENTER
            textSize = 8.5f
            typeface = Typeface.create("sans-serif", Typeface.BOLD)
            width = (34 * density).toInt()
            height = (34 * density).toInt()
        }
        val name = TextView(context).apply {
            setTextColor(Color.WHITE)
            textSize = 13f
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        }
        val meta = TextView(context).apply {
            setTextColor(0x8AFFFFFF.toInt())
            textSize = 9.5f
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }
        val texts = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding((10 * density).toInt(), 0, 0, 0)
            addView(name)
            addView(meta)
        }
        return LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(
                (10 * density).toInt(),
                (6 * density).toInt(),
                (10 * density).toInt(),
                (6 * density).toInt(),
            )
            setBackgroundResource(R.drawable.row_background)
            layoutParams = AbsListView.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                (50 * density).toInt(),
            )
            addView(badge)
            addView(texts, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
            tag = RowHolder(badge, name, meta)
        }
    }

    private class RowHolder(
        val badge: TextView,
        val name: TextView,
        val meta: TextView,
    )

    private companion object {
        val DATE: SimpleDateFormat = SimpleDateFormat("d MMM", Locale.getDefault())
    }
}
