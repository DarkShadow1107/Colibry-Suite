package com.colibry.desktop.linux

fun main() {
    val gib = 1024L * 1024 * 1024
    check(DeviceRecommendation.assess(0).suggestion == "Unavailable")
    check(DeviceRecommendation.assess(3 * gib).suggestion == "Alpine with Xfce")
    check(DeviceRecommendation.assess(4 * gib).suggestion == "Debian or Alpine with Xfce")
    check(DeviceRecommendation.assess(8 * gib).suggestion == "Any of the listed Linux desktops")
    check(DeviceRecommendation.assess(12 * gib, 150.0).suggestion == "Debian or Alpine with Xfce")
    check(DeviceRecommendation.assess(12 * gib, 350.0).suggestion == "Any of the listed Linux desktops")
    println("Device recommendation boundaries passed.")
}
