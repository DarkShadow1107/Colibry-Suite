package com.colibry.weather

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.res.ColorStateList
import android.content.Intent
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Build
import android.view.Gravity
import android.view.ViewGroup
import android.view.View
import android.widget.AdapterView
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.CheckBox
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.SeekBar
import android.widget.Spinner
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate

class WidgetConfigActivity : Activity() {
    private data class CityOption(val index: Int, val label: String, val key: String = "")

    @Suppress("DEPRECATION")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)

        val widgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        window.statusBarColor = Color.rgb(9, 7, 18)
        window.navigationBarColor = Color.rgb(9, 7, 18)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(true)
        }

        val previous = WidgetPreferences.read(this, widgetId)
        val cities = readCities()
        val schemes = listOf("Zenith Cyan", "Aurora Violet", "Solar Amber", "Monochrome", "Deep Ocean", "Rose Nebula")
        val widgetInfo = AppWidgetManager.getInstance(this).getAppWidgetInfo(widgetId)
        val widgetLabel = widgetInfo?.loadLabel(packageManager)?.toString()?.ifBlank { "Weather widget" } ?: "Weather widget"
        val providerClass = widgetInfo?.provider?.className.orEmpty()
        val supportsClock = providerClass.contains("HourlyWeatherWidgetProvider") ||
            providerClass.contains("DailyClockWeatherWidgetProvider")
        val hasFixedClock = providerClass.contains("DailyClockWeatherWidgetProvider")
        val previewProvider = when (providerClass.substringAfterLast('.')) {
            "CurrentWeatherWidgetProvider" -> CurrentWeatherWidgetProvider()
            "DetailsWeatherWidgetProvider" -> DetailsWeatherWidgetProvider()
            "HourlyWeatherWidgetProvider" -> HourlyWeatherWidgetProvider()
            "DailyWeatherWidgetProvider" -> DailyWeatherWidgetProvider()
            "DailyClockWeatherWidgetProvider" -> DailyClockWeatherWidgetProvider()
            "MetricsWeatherWidgetProvider" -> MetricsWeatherWidgetProvider()
            "MoonPhaseWidgetProvider" -> MoonPhaseWidgetProvider()
            "CosmosWidgetProvider" -> CosmosWidgetProvider()
            else -> null
        }

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 22, 24, 24)
            elevation = 8f
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(Color.rgb(12, 10, 26), Color.rgb(24, 20, 48)),
            ).apply {
                setStroke(1, Color.argb(85, 154, 177, 255))
                cornerRadius = 34f
            }
        }

        root.addView(sectionLabel("WIDGET EDITOR"), marginParams(bottom = 6))
        root.addView(TextView(this).apply {
            text = "Customize $widgetLabel"
            textSize = 25f
            setTextColor(Color.WHITE)
            setTypeface(typeface, android.graphics.Typeface.BOLD)
        }, fullWidth())
        root.addView(TextView(this).apply {
            text = "Tune the data, appearance, and density without recreating it."
            textSize = 14f
            setTextColor(Color.rgb(175, 176, 195))
        }, marginParams(top = 6, bottom = 22))

        root.addView(sectionLabel("DATA SOURCE"), marginParams(bottom = 6))

        root.addView(label("City"), marginParams(bottom = 6))
        val citySpinner = Spinner(this)
        citySpinner.adapter = ArrayAdapter(
            this,
            android.R.layout.simple_spinner_item,
            cities.map { it.label },
        ).also { it.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item) }
        citySpinner.background = fieldBackground()
        citySpinner.setPadding(14, 0, 14, 0)
        val selectedCity = cities.indexOfFirst {
            if (previous.cityKey.isEmpty()) it.index == previous.cityIndex else it.key == previous.cityKey
        }
        citySpinner.setSelection(if (selectedCity >= 0) selectedCity else 0)
        root.addView(citySpinner, fullWidth())

        val preview = FrameLayout(this)
        val previewLabel = sectionLabel("LIVE PREVIEW")
        val sample = sampleForecast()
        val density = resources.displayMetrics.density
        val previewHeight = maxOf(widgetInfo?.minHeight ?: 0, (132 * density).toInt())
        if (previewProvider != null) {
            root.addView(previewLabel, marginParams(top = 16, bottom = 6))
            root.addView(preview, marginParams(bottom = 18).apply { height = previewHeight })
        }
        var updatePreview: () -> Unit = {}

        root.addView(sectionLabel("APPEARANCE"), marginParams(bottom = 6))

        val transparencyLabel = label("Opacity  ${previous.alpha}%")
        root.addView(transparencyLabel, marginParams(top = 20, bottom = 2))
        val transparency = SeekBar(this).apply {
            max = 80
            progress = (previous.alpha.coerceIn(20, 100) - 20)
            progressTintList = ColorStateList.valueOf(Color.rgb(0, 229, 255))
            thumbTintList = ColorStateList.valueOf(Color.rgb(0, 229, 255))
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(seekBar: SeekBar?, value: Int, fromUser: Boolean) {
                    transparencyLabel.text = "Opacity  ${value + 20}%"
                    updatePreview()
                }
                override fun onStartTrackingTouch(seekBar: SeekBar?) = Unit
                override fun onStopTrackingTouch(seekBar: SeekBar?) = Unit
            })
        }
        root.addView(transparency, fullWidth())

        root.addView(label("Color scheme"), marginParams(top = 20, bottom = 6))
        val schemeSpinner = Spinner(this)
        schemeSpinner.adapter = ArrayAdapter(
            this,
            android.R.layout.simple_spinner_item,
            schemes,
        ).also { it.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item) }
        schemeSpinner.background = fieldBackground()
        schemeSpinner.setPadding(14, 0, 14, 0)
        schemeSpinner.setSelection(previous.scheme.coerceIn(0, schemes.lastIndex))
        root.addView(schemeSpinner, fullWidth())

        root.addView(sectionLabel("CONTENT"), marginParams(top = 20, bottom = 2))

        val showLocation = CheckBox(this).apply {
            text = "Show city name"
            setTextColor(Color.rgb(220, 224, 238))
            isChecked = previous.showLocation
            buttonTintList = ColorStateList.valueOf(Color.rgb(0, 229, 255))
        }
        root.addView(showLocation, marginParams(top = 14))

        val showCondition = CheckBox(this).apply {
            text = "Show weather condition"
            setTextColor(Color.rgb(220, 224, 238))
            isChecked = previous.showCondition
            buttonTintList = ColorStateList.valueOf(Color.rgb(0, 229, 255))
        }
        root.addView(showCondition, marginParams(top = 2))

        fun choices(title: String, entries: List<String>, selected: Int): Spinner {
            root.addView(label(title), marginParams(top = 14, bottom = 6))
            return Spinner(this).apply {
                adapter = ArrayAdapter(this@WidgetConfigActivity, android.R.layout.simple_spinner_item, entries)
                    .also { it.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item) }
                background = fieldBackground()
                setSelection(selected.coerceAtLeast(0))
                root.addView(this, fullWidth())
            }
        }
        val temperatureUnits = listOf("", "celsius", "fahrenheit")
        val windUnits = listOf("", "kmh", "mph")
        val temperature = choices("Temperature", listOf("Follow app", "Celsius", "Fahrenheit"),
            temperatureUnits.indexOf(previous.temperatureUnit))
        val metrics = when (previewProvider) {
            is DetailsWeatherWidgetProvider -> WidgetMetric.entries.filter { it != WidgetMetric.UV }
            is MetricsWeatherWidgetProvider -> WidgetMetric.entries.filter { it != WidgetMetric.FEELS }
            else -> emptyList()
        }
        val wind = if (metrics.isNotEmpty()) choices("Wind speed",
            listOf("Follow app", "km/h", "mph"), windUnits.indexOf(previous.windUnit)) else null
        val metricOptions = metrics.associateWith { metric ->
            CheckBox(this).apply {
                text = metric.label
                setTextColor(Color.rgb(220, 224, 238))
                isChecked = previous.hiddenMetrics and metric.bit == 0
                root.addView(this, fullWidth())
            }
        }

        val showClock = if (supportsClock && !hasFixedClock) {
            CheckBox(this).apply {
                text = "Show local city clock"
                setTextColor(Color.rgb(220, 224, 238))
                isChecked = previous.showClock
                buttonTintList = ColorStateList.valueOf(Color.rgb(0, 229, 255))
            }.also { root.addView(it, marginParams(top = 2)) }
        } else {
            null
        }

        val clockPositionSpinner = if (hasFixedClock) {
            root.addView(label("Clock position"), marginParams(top = 16, bottom = 6))
            Spinner(this).apply {
                adapter = ArrayAdapter(
                    this@WidgetConfigActivity,
                    android.R.layout.simple_spinner_item,
                    listOf("Left · 2 columns", "Right · 2 columns"),
                ).also { it.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item) }
                background = fieldBackground()
                setPadding(14, 0, 14, 0)
                setSelection(previous.clockSide.coerceIn(0, 1))
                root.addView(this, marginParams(bottom = 4))
            }
        } else {
            null
        }

        val clockFormat = if (supportsClock) choices("Clock format", listOf("24-hour", "12-hour"), previous.clockFormat.coerceIn(0, 1)) else null
        fun selectedStyle(): WidgetStyle {
            val city = cities.getOrElse(citySpinner.selectedItemPosition) { cities.first() }
            return previous.copy(
                cityIndex = city.index,
                cityKey = city.key,
                alpha = transparency.progress + 20,
                scheme = schemeSpinner.selectedItemPosition,
                showLocation = showLocation.isChecked,
                showCondition = showCondition.isChecked,
                showClock = hasFixedClock || (showClock?.isChecked ?: previous.showClock),
                clockSide = clockPositionSpinner?.selectedItemPosition ?: previous.clockSide,
                temperatureUnit = temperatureUnits.getOrElse(temperature.selectedItemPosition) { "" },
                windUnit = wind?.let { windUnits.getOrElse(it.selectedItemPosition) { "" } } ?: previous.windUnit,
                clockFormat = clockFormat?.selectedItemPosition ?: previous.clockFormat,
                hiddenMetrics = metricOptions.entries.fold(0) { bits, (metric, toggle) ->
                    if (toggle.isChecked) bits else bits or metric.bit
                },
            )
        }
        val snapshots = mutableMapOf<Int, WidgetSnapshot?>()
        updatePreview = {
            if (previewProvider != null) {
                val style = selectedStyle()
                if (!snapshots.containsKey(style.cityIndex)) {
                    snapshots[style.cityIndex] = WidgetSnapshot.read(this, style.cityIndex, style.cityKey)
                }
                val snapshot = snapshots[style.cityIndex]
                previewLabel.text = if (snapshot == null) "LIVE PREVIEW · SAMPLE WEATHER" else "LIVE PREVIEW"
                val content = previewProvider.render(this, style, snapshot ?: sample, (preview.width / density).toInt())
                val existing = preview.getChildAt(0)
                if (existing == null) preview.addView(content.apply(this, preview))
                else content.reapply(this, existing)
            }
        }
        listOfNotNull(citySpinner, schemeSpinner, clockPositionSpinner, temperature, wind, clockFormat).forEach { spinner ->
            spinner.onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
                override fun onItemSelected(parent: AdapterView<*>?, view: View?, position: Int, id: Long) = updatePreview()
                override fun onNothingSelected(parent: AdapterView<*>?) = Unit
            }
        }
        (listOfNotNull(showLocation, showCondition, showClock) + metricOptions.values).forEach { toggle ->
            toggle.setOnCheckedChangeListener { _, _ -> updatePreview() }
        }
        preview.addOnLayoutChangeListener { _, left, _, right, _, oldLeft, _, oldRight, _ ->
            if (right - left != oldRight - oldLeft) updatePreview()
        }

        if (hasFixedClock) {
            root.addView(TextView(this).apply {
                text = "The city clock is always shown in the 5×2 layout and uses the selected weather city."
                textSize = 11f
                setTextColor(Color.rgb(150, 157, 181))
            }, marginParams(top = 4))
        }

        root.addView(TextView(this).apply {
            text = "Uses the latest saved snapshot. To edit later, long-press the widget and choose Configure."
            textSize = 11f
            setTextColor(Color.rgb(177, 187, 204))
        }, marginParams(top = 12))

        val save = Button(this).apply {
            text = "Save widget"
            setTextColor(Color.WHITE)
            textSize = 14f
            isAllCaps = false
            minHeight = 52
            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(Color.rgb(0, 184, 201), Color.rgb(40, 116, 190)),
            ).apply { cornerRadius = 22f }
            setOnClickListener {
                WidgetPreferences.save(
                    this@WidgetConfigActivity,
                    widgetId,
                    selectedStyle(),
                )
                sendBroadcast(Intent(MainActivity.ACTION_UPDATE_WIDGETS).setPackage(packageName))
                WeatherWidgetRefresh.syncSchedule(this@WidgetConfigActivity)
                setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
                finish()
            }
        }
        root.addView(save, marginParams(top = 28))

        val scroll = android.widget.ScrollView(this).apply {
            setPadding(10, 10, 10, 10)
            clipToPadding = false
            setBackgroundColor(Color.rgb(6, 5, 14))
            addView(root)
        }
        scroll.setOnApplyWindowInsetsListener { view, insets ->
            val top: Int
            val bottom: Int
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val bars = insets.getInsets(android.view.WindowInsets.Type.systemBars())
                top = bars.top
                bottom = bars.bottom
            } else {
                @Suppress("DEPRECATION")
                top = insets.systemWindowInsetTop
                @Suppress("DEPRECATION")
                bottom = insets.systemWindowInsetBottom
            }
            view.setPadding(10, top + 10, 10, bottom + 10)
            insets
        }
        setContentView(scroll)
        scroll.requestApplyInsets()
    }

    private fun readCities(): List<CityOption> {
        val raw = getSharedPreferences(MainActivity.PREFS, MODE_PRIVATE)
            .getString(MainActivity.KEY_LOCATIONS, "[]") ?: "[]"
        return try {
            val cities = JSONArray(raw)
            buildList {
                add(CityOption(-1, "Current selected city"))
                for (i in 0 until cities.length()) {
                    val city = cities.optJSONObject(i) ?: continue
                    val name = city.optString("name", "City $i")
                    val country = city.optString("country", "")
                    add(CityOption(i, if (country.isBlank() || country == "null") name else "$name, $country",
                        WidgetForecasts.key(city).orEmpty()))
                }
            }
        } catch (_: Exception) {
            listOf(CityOption(-1, "Current selected city"))
        }
    }

    private fun sampleForecast(): WidgetSnapshot {
        val hourly = JSONArray()
        val daily = JSONArray()
        val today = LocalDate.now()
        repeat(6) { index ->
            hourly.put(JSONObject().put("time", "${today}T${12 + index}:00").put("temperature", 17 + index))
            daily.put(JSONObject().put("date", today.plusDays(index.toLong()).toString())
                .put("minTemp", 12).put("maxTemp", 20 + index).put("weatherCode", index % 3))
        }
        return WidgetSnapshot(
            city = "Sample city", country = "", temperature = 17.0, feelsLike = 16.0,
            humidity = 62, windSpeed = 12.0, pressure = 1014.0, uvIndex = 3.0,
            code = 2, condition = "Partly cloudy", isDay = true, utcOffsetSeconds = 0,
            hourly = hourly, daily = daily, temperatureUnit = "celsius", windUnit = "kmh",
            timeZone = java.util.TimeZone.getDefault().id,
        )
    }

    private fun label(text: String) = TextView(this).apply {
        this.text = text
        textSize = 14f
        setTextColor(Color.rgb(220, 224, 238))
    }

    private fun sectionLabel(text: String) = TextView(this).apply {
        this.text = text
        textSize = 11f
        letterSpacing = 0.16f
        setTextColor(Color.rgb(0, 229, 255))
        setTypeface(typeface, android.graphics.Typeface.BOLD)
    }

    private fun fieldBackground() = GradientDrawable().apply {
        setColor(Color.argb(45, 255, 255, 255))
        setStroke(1, Color.argb(95, 154, 177, 255))
        cornerRadius = 16f
    }

    private fun fullWidth() = LinearLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT,
        ViewGroup.LayoutParams.WRAP_CONTENT,
    )

    private fun marginParams(top: Int = 0, bottom: Int = 0) = fullWidth().apply {
        setMargins(0, top, 0, bottom)
    }
}
