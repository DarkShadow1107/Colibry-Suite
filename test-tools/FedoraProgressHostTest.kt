package com.colibry.desktop.linux

/** Standalone host test; does not compile or package the Android app. */
fun main() {
    val updates = mutableListOf<Pair<String, Double?>>()
    val parser = FedoraProgress { label, percent -> updates += label to percent }
    fun feed(text: String) = text.toCharArray().let { parser.accept(it, it.size) }
    feed("COLIBRY_PHASE:Installing desktop ")
    feed("packages\n\u001b[32m[  5/20 ]\u001b[0m\r")
    check(updates == listOf("Installing desktop packages" to null, "Current package transaction" to 25.0))
    feed("[21/20]\n[0/0]\n")
    check(updates.size == 2)
    feed("COLIBRY_PHASE:Checking desktop icons\n[1/2]\n")
    check(updates.last() == "Checking desktop icons" to null && updates.size == 3)
    println("Fedora progress parser: split lines, ANSI, invalid counts and phase reset passed.")
}
