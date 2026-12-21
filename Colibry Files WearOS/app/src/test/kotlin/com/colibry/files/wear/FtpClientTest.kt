package com.colibry.files.wear

import java.io.File
import java.io.IOException
import java.net.InetAddress
import java.net.ServerSocket
import java.util.concurrent.FutureTask
import java.util.concurrent.TimeUnit
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class FtpClientTest {
    private val loopback = InetAddress.getByName("127.0.0.1")

    // Exercise both FTP channels, including the final reply after the data socket closes.
    private fun withServer(legacy: Boolean, test: (FtpClient) -> Unit) {
        ServerSocket(0, 1, loopback).use { server ->
            val task = FutureTask {
                server.accept().use { socket ->
                    socket.soTimeout = 5000
                    val reader = socket.getInputStream().bufferedReader()
                    val writer = socket.getOutputStream().bufferedWriter()
                    fun reply(text: String) {
                        writer.write("$text\r\n")
                        writer.flush()
                    }
                    reply("220 Ready")
                    var attemptedMlsd = false
                    while (true) {
                        when (val command = reader.readLine() ?: break) {
                            "USER anonymous" -> reply("230 Logged in")
                            "TYPE I" -> reply("200 OK")
                            "CWD /" -> reply("250 OK")
                            "PASV" -> ServerSocket(0, 1, loopback).use { passive ->
                                passive.soTimeout = 5000
                                val port = passive.localPort
                                reply("227 Passive (127,0,0,1,${port / 256},${port % 256})")
                                val request = reader.readLine()
                                passive.accept().use { data ->
                                    if (legacy && request == "MLSD") {
                                        check(!attemptedMlsd)
                                        attemptedMlsd = true
                                        reply("502 Unsupported")
                                    } else {
                                        reply("150 Opening")
                                        val body = when (request) {
                                            "MLSD" -> "Type=cdir; .\r\nType=dir; Apps\r\n" +
                                                "size=42;type=file; Fișiere noi.apk\r\ntype=file; ../outside.apk\r\n"
                                            "LIST" -> "-rw-r--r-- 1 owner group 42 Jan 01 10:20 Files beta.apk\r\n"
                                            "RETR /bad.apk" -> "partial"
                                            else -> error("Unexpected data command $request")
                                        }
                                        data.getOutputStream().write(body.toByteArray())
                                    }
                                }
                                if (request == "RETR /bad.apk") reply("426 Aborted")
                                else if (!legacy || request != "MLSD") reply("226 Complete")
                            }
                            else -> error("Unexpected command $command")
                        }
                    }
                }
            }
            Thread(task).apply { isDaemon = true }.start()
            FtpClient("127.0.0.1", server.localPort, "anonymous", "").use(test)
            task.get(5, TimeUnit.SECONDS)
        }
    }

    @Test fun machineListingPreservesNamesAndExcludesInvalidPaths() = withServer(false) { client ->
        assertEquals(listOf(
            RemoteEntry("Apps", "/Apps", true, 0),
            RemoteEntry("Fișiere noi.apk", "/Fișiere noi.apk", false, 42),
        ), client.list("/"))
    }

    @Test fun unsupportedMlsdFallsBackOncePerConnection() = withServer(true) { client ->
        repeat(2) { assertEquals("/Files beta.apk", client.list("/").single().path) }
    }

    @Test fun interruptedApkIsNotReportedAsComplete() = withServer(false) { client ->
        val temp = File.createTempFile("ftp-test", ".part")
        try {
            val error = assertThrows(IOException::class.java) { client.download("/bad.apk", temp) {} }
            assertEquals("Aborted", error.message)
        } finally { temp.delete() }
    }
}
