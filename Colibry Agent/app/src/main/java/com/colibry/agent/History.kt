package com.colibry.agent

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import androidx.room.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.security.KeyStore
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

data class ApprovedPage(val key: String, val captured: Long, val excerpt: String) {
    val date get() = java.text.DateFormat.getDateTimeInstance().format(java.util.Date(captured))
}
data class Turn(val question: String, val answer: String, val refs: List<String> = emptyList(),
                val approved: List<ApprovedPage> = emptyList(), val usage: InferenceStats? = null)
data class Step(val tool: String, val arg: String, val result: String = "")
data class SavedImage(val number: Int, val origin: String) {
    val label get() = "Image $number"
    fun key(session: String) = "image:$session:$number"
    fun source(session: String) = Source(label, image = true, origin = origin, number = number, savedKey = key(session))
}
data class Session(
    val id: String = UUID.randomUUID().toString(),
    val project: String = "",
    val turns: List<Turn> = emptyList(),
    val task: String = "",
    val steps: List<Step> = emptyList(),
    val draft: String = "",
    val previous: String = "",
    val actions: List<String> = emptyList(),
    val name: String = "",
    val sources: List<String> = emptyList(),
    val images: List<SavedImage> = emptyList(),
    val nextImage: Int = 1,
    val work: Boolean = false,
) {
    val title get() = name.ifBlank {
        (if (id.startsWith("live:")) "Live · " else "") +
            task.ifBlank { turns.firstOrNull()?.question.orEmpty() }.ifBlank { "New conversation" }.take(70)
    }
    fun matches(query: String): Boolean {
        fun hit(text: String) = text.contains(query, ignoreCase = true)
        return hit(title) || hit(project.ifBlank { "Personal" }) || hit(task) || hit(draft) ||
            turns.any { hit(it.question) || hit(it.answer) || it.refs.any(::hit) } ||
            images.any { hit(it.label) } || sources.any(::hit) || steps.any { hit(it.tool) || hit(it.arg) || hit(it.result) }
    }
    fun markdown() = buildString {
        appendLine("# $title")
        if (project.isNotBlank()) appendLine("\nProject: $project")
        if (images.isNotEmpty()) appendLine("\nSaved images (labels only): ${images.joinToString { it.label }}")
        for ((i, t) in turns.withIndex()) {
            appendLine("\n## Turn ${i+1}\n\n**You**\n\n${t.question}\n\n**Agent**\n\n${t.answer}")
            if (t.refs.isNotEmpty()) appendLine("\n### Sources")
            t.refs.forEach { appendLine("\n> ${it.replace("\n", "\n> ")}") }
        }
        if (task.isNotBlank()) appendLine("\n## Work request\n\n$task")
        if (sources.isNotEmpty()) appendLine("\n### Work sources\n\n${sources.joinToString("\n\n")}")
        steps.forEachIndexed { i, s ->
            appendLine("\n### ${i+1}. ${s.tool}\n\n${s.arg}\n\n${s.result.ifBlank { "Pending" }}")
        }
        if (draft.isNotBlank()) appendLine("\n## Draft\n\n$draft")
        if (previous.isNotBlank()) appendLine("\n## Previous draft\n\n$previous")
        if (actions.isNotEmpty()) appendLine("\n## Activity\n\n${actions.joinToString("\n\n")}")
    }
    fun json() = JSONObject().put("project", project).put("task", task).put("work", work)
        .put("name", name).put("sources", JSONArray(sources))
        .put("images", JSONArray(images.map { JSONArray(listOf(it.number, it.origin)) })).put("nextImage", nextImage)
        .put("draft", draft).put("previous", previous).put("actions", JSONArray(actions))
        .put("steps", JSONArray(steps.map { JSONArray(listOf(it.tool, it.arg, it.result)) }))
        .put("turns", JSONArray(turns.map { turn ->
            val pages = turn.approved.map { JSONArray(listOf(it.key, it.captured, it.excerpt)) }
            JSONArray(listOf(turn.question, turn.answer, JSONArray(turn.refs), JSONArray(pages))).also { row ->
                turn.usage?.let { row.put(JSONArray(listOf(it.capacity, it.prompt, it.decoded, it.omitted, it.previous, it.stopReason))) }
            }
        }))

    companion object {
        fun read(id: String, json: JSONObject) = Session(id, json.getString("project"),
            json.getJSONArray("turns").mapRows { row ->
                Turn(row.getString(0), row.getString(1), row.getJSONArray(2).strings(),
                    row.optJSONArray(3)?.mapRows { ApprovedPage(it.getString(0), it.getLong(1), it.getString(2)) }.orEmpty(),
                    row.optJSONArray(4)?.let { InferenceStats(it.getInt(0), it.getInt(1), it.getInt(2), it.getInt(3), it.getInt(4), it.optString(5, "")) })
            },
            json.getString("task"),
            json.getJSONArray("steps").mapRows { Step(it.getString(0), it.getString(1), it.getString(2)) },
            json.getString("draft"), json.getString("previous"), json.getJSONArray("actions").strings(),
            json.optString("name"), json.optJSONArray("sources")?.strings().orEmpty(),
            json.optJSONArray("images")?.mapRows { SavedImage(it.getInt(0), it.getString(1)) }.orEmpty(),
            json.optInt("nextImage", 1), json.optBoolean("work", false))
    }
}
fun JSONArray.strings() = List(length()) { getString(it) }
private fun <T> JSONArray.mapRows(parse: (JSONArray) -> T) = List(length()) { parse(getJSONArray(it)) }

@Entity
data class Record(@PrimaryKey val id: String, val updated: Long, val encrypted: ByteArray)

@Dao
interface Records {
    @Query("SELECT id FROM Record WHERE id NOT LIKE 'image:%' ORDER BY updated DESC") suspend fun ids(): List<String>
    @Query("SELECT id FROM Record WHERE id LIKE 'browser:%' ORDER BY updated DESC LIMIT :limit OFFSET :offset")
    suspend fun browserIds(limit: Int, offset: Int): List<String>
    @Query("SELECT substr(encrypted, :start, 524288) FROM Record WHERE id=:id")
    suspend fun chunk(id: String, start: Int): ByteArray?
    @Insert(onConflict = OnConflictStrategy.REPLACE) suspend fun save(record: Record)
    @Query("DELETE FROM Record WHERE id=:id OR id LIKE 'image:' || :id || ':%'") suspend fun delete(id: String)
    @Query("DELETE FROM Record") suspend fun clear()
}

@Database(entities = [Record::class], version = 1, exportSchema = false)
abstract class AgentDb : RoomDatabase() {
    abstract fun records(): Records
}

class History(private val c: Context) {
    companion object {
        private var shared: History? = null
        @Synchronized fun shared(context: Context) =
            shared ?: History(context.applicationContext).also { shared = it }
    }
    val browserRevision = MutableStateFlow(0L)
    @Volatile var cleared = 0L
        private set
    private val db = Room.databaseBuilder(c, AgentDb::class.java, "agent.db").build()
    private val store = db.records()
    private val mutex = Mutex()
    private val alias = "agent-history-v1"
    private fun key(): SecretKey {
        val keys = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (keys.getKey(alias, null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance("AES", "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setKeySize(256)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
        }.generateKey()
    }
    suspend fun load() = mutex.withLock {
        withContext(Dispatchers.IO) {
            store.ids().associateWith { JSONObject(String(read(it), Charsets.UTF_8)) }
        }
    }
    private suspend fun browserSession(id: String): Session {
        require(id.startsWith("browser:"))
        return Session.read(id, JSONObject(String(read(id), Charsets.UTF_8)))
    }
    suspend fun browserChats(limit: Int = -1, offset: Int = 0) = mutex.withLock {
        withContext(Dispatchers.IO) { store.browserIds(limit, offset).map { browserSession(it) } }
    }
    suspend fun browserChat(id: String) = mutex.withLock {
        withContext(Dispatchers.IO) { browserSession(id) }
    }
    // Never resurrect a conversation removed or cleared while inference was running.
    suspend fun appendBrowser(previous: Session, turn: Turn, epoch: Long) = mutex.withLock {
        withContext(Dispatchers.IO) {
            check(previous.id.startsWith("browser:") && epoch == cleared) { "History was cleared." }
            val current = if (previous.turns.isEmpty()) previous else browserSession(previous.id)
            check(current.turns == previous.turns) { "History changed. Reopen this chat." }
            val next = current.copy(turns = current.turns + turn)
            write(next.id, next.json().toString().toByteArray())
            browserRevision.value++
            next
        }
    }
    suspend fun renameBrowser(id: String, name: String) = mutex.withLock {
        withContext(Dispatchers.IO) {
            val next = browserSession(id).copy(name = name)
            write(id, next.json().toString().toByteArray())
            browserRevision.value++
        }
    }
    private suspend fun read(id: String): ByteArray {
        // A long conversation can exceed Android's CursorWindow row limit.
        val data = java.io.ByteArrayOutputStream()
        do {
            val chunk = checkNotNull(store.chunk(id, data.size() + 1)) { "Saved image unavailable. Reattach it." }
            data.write(chunk)
        } while (chunk.size == 524288)
        val bytes = data.toByteArray()
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, 12))
        cipher.updateAAD(id.toByteArray())
        return cipher.doFinal(bytes, 12, bytes.size - 12)
    }
    suspend fun image(id: String) = mutex.withLock {
        require(id.startsWith("image:"))
        withContext(Dispatchers.IO) { read(id) }
    }
    private suspend fun write(id: String, content: ByteArray) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        cipher.updateAAD(id.toByteArray())
        store.save(Record(id, System.currentTimeMillis(), cipher.iv + cipher.doFinal(content)))
    }
    suspend fun saveSession(session: Session, additions: List<Source> = emptyList(),
                            removed: List<SavedImage> = emptyList()) = mutex.withLock {
        withContext(Dispatchers.IO) {
            db.withTransaction {
                for (source in additions) {
                    val image = session.images.first { it.number == source.number }
                    val bytes = source.savedKey?.let { read(it) } ?: source.inputBytes(c)
                    write(image.key(session.id), bytes)
                }
                removed.forEach { store.delete(it.key(session.id)) }
                write(session.id, session.json().toString().toByteArray())
            }
        }
    }
    suspend fun save(id: String, json: JSONObject) = mutex.withLock {
        withContext(Dispatchers.IO) { write(id, json.toString().toByteArray()) }
    }
    suspend fun delete(id: String) = mutex.withLock {
        store.delete(id)
        if (id.startsWith("browser:")) browserRevision.value++
    }
    suspend fun clear() = mutex.withLock {
        store.clear()
        cleared++
        browserRevision.value++
        withContext(Dispatchers.IO) {
            KeyStore.getInstance("AndroidKeyStore").apply { load(null); deleteEntry(alias) }
        }
    }
}
