"""Offline Agent source checks. No Gradle, native toolchain or model downloads."""
import json
import re
import sqlite3
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "Colibry Agent"
MAIN = APP / "app/src/main"
KT = MAIN / "java/com/colibry/agent"
ANDROID = "{http://schemas.android.com/apk/res/android}"


def read(path):
    return path.read_text(encoding="utf-8")


class AgentChecks(unittest.TestCase):
    def test_partial_output_and_repetition_guard(self):
        native = read(MAIN / "cpp/agent.cpp")
        model = read(KT / "Models.kt")
        self.assertIn('\"emit\", \"([B)Z\"', native)
        self.assertIn("CallBooleanMethod(sink, emit", native)
        self.assertIn("llama_sampler_init_dry", native)
        self.assertIn("fun emit(piece: ByteArray): Boolean", model)
        self.assertIn("repeatedTail(text)", model)
        self.assertIn('it.optString(5, "")', read(KT / "History.kt"))
        self.assertIn("partialReply = true", read(KT / "BrowserChatService.kt"))
        self.assertIn("Continue reply", read(KT / "AgentScreen.kt"))
        for reason in ("Time limit reached", "Context window full", "Reply token limit reached"):
            self.assertIn(reason, model)

    def test_user_commands_and_constrained_planning(self):
        model = read(KT / "AgentModel.kt")
        self.assertIn("direct.tool !in planTools", model)
        self.assertIn("requestedProviders(task, engines)", model)
        self.assertIn("grammar = Tools.planGrammar(allowed)", model)
        self.assertIn("Tools.reviewedPlan(plan, allowed", model)
        self.assertIn("llama_sampler_init_grammar", read(MAIN / "cpp/agent.cpp"))
        self.assertIn("if (step.tool in Tools.external)", model)
        self.assertIn("if (busy || confirmStep != i) return", model)
        self.assertIn('check(!temporary && enabled("search")', model)

    def test_processor_comparison_uses_actual_backend(self):
        model = read(KT / "AgentModel.kt")
        self.assertIn("check(actualGpu == gpu)", model)
        self.assertIn("trial = 4096", model)
        self.assertIn("gpuWon(cpu, gpu)", model)
        self.assertIn("photos || measuredWin", read(KT / "Generation.kt"))
        self.assertIn("vm.compareProcessors(pack)", read(KT / "ContextPanel.kt"))

    def test_windows_native_metadata(self):
        cmake = read(MAIN / "cpp/CMakeLists.txt")
        self.assertIn('string(SHA256 agent_build_id "${CMAKE_BINARY_DIR}")', cmake)
        for prop in ("SOURCE_DIR", "BINARY_DIR", "SUBBUILD_DIR"):
            self.assertIn(prop + ' "${kai_root}/', cmake)
        self.assertIn("set_property(TARGET kleidiai PROPERTY EXPORT_COMPILE_COMMANDS OFF)", cmake)
        self.assertIn("GGML_CPU_KLEIDIAI ON", cmake)

    def test_context_and_audio_wiring(self):
        models = read(KT / "Models.kt")
        cpp = read(MAIN / "cpp/agent.cpp")
        tiers = re.search(r"contextTiers = listOf\(([\d, ]+)\)", models)
        self.assertEqual(list(map(int, tiers[1].split(","))), [4096, 8192, 16384, 32768, 65536, 128000, 196608, 262144])
        self.assertIn("capacity <= pack.maxContext", models)
        self.assertIn("llama_model_n_ctx_train", cpp)
        self.assertIn('\"stats\", \"(IIII)V\"', cpp)
        self.assertIn("jboolean fill", cpp)
        self.assertIn("llama_batch_ext_add_token", cpp)
        self.assertNotRegex(cpp, r"\b(llama_decode|llama_batch_get_one)\(")
        self.assertIn("mtmd_helper_gen_audio_step_gen", cpp)
        self.assertIn("listOf(text), seconds = 120, speaker = playback", read(KT / "Live.kt"))
        self.assertNotIn("verifiedSpeech", read(KT / "Live.kt"))
        self.assertEqual(read(KT / "AgentScreen.kt").count("RecordingWave(vm)"), 2)

    def test_native_only_voices(self):
        cmake = read(MAIN / "cpp/CMakeLists.txt")
        self.assertNotIn("flite", cmake.lower())
        self.assertIn("agent PRIVATE speech_detector", cmake)
        self.assertFalse(any(MAIN.rglob("Pocket*")))
        bridge = read(MAIN / "cpp/agent.cpp")
        self.assertNotIn("pocket", (bridge + cmake).lower())
        live = read(KT / "Live.kt")
        self.assertNotIn("TextToSpeech", live)
        voices = live.split("enum class AgentVoice", 1)[1].split("companion object", 1)[0]
        self.assertEqual(re.findall(r'\b[A-Z]+\("(\w+)",', voices), ["Mira", "Rowan"])
        transfer = read(KT / "Transfers.kt")
        self.assertNotIn("voicesOnly", transfer)
        self.assertIn('"models/pocket").deleteRecursively()', read(KT / "AgentModel.kt"))
        self.assertIn("verify(file, part)", transfer)
        choices = read(KT / "Preferences.kt")
        self.assertIn("vm.previewVoice(choice)", choices)
        self.assertIn("vm.chooseVoice(choice)", choices)
        self.assertNotRegex(choices, r'(?i)\b(?:male|female)\b')

    def test_private_memory_live_and_model_status(self):
        model = read(KT / "AgentModel.kt")
        self.assertIn("!temporary && memoryEnabled", model)
        self.assertIn("liveHistory && !temporary", model)
        self.assertIn("if (savingLive) saveSession(transcriptSession)", model)
        self.assertIn("Turn(question, answer))", model)
        self.assertIn("readMemory(it)", read(KT / "MainActivity.kt"))
        self.assertIn("notes.length <= MEMORY_LIMIT", read(KT / "Memory.kt"))
        self.assertIn("ThemePicker(vm)", read(KT / "Library.kt"))
        context = read(KT / "ContextPanel.kt")
        self.assertNotIn("advertisedMem", context)
        for field in ("memory.totalMem", "memory.availMem", "Engine.status.collectAsState()", "Engine.unload()"):
            self.assertIn(field, context)
        native = read(MAIN / "cpp/agent.cpp")
        self.assertIn('river ? "male" : "female"', native)
        self.assertIn('GetObjectClass(sink), "loaded", "(Z)V"', native)
        self.assertIn("voice == AgentVoice.RIVER", read(KT / "Models.kt"))
        self.assertIn("neuralPhrases(sentences, personality)", model)

    def test_speech_delivery_and_hands_free_timing(self):
        cmake = read(MAIN / "cpp/CMakeLists.txt")
        self.assertIn("SHA256=f1bed2fb25b63fb7b1a55d64090c993c9c9167b28485ae0bcdd81cf6ede96aea", cmake)
        bridge = read(MAIN / "cpp/voices.c")
        self.assertIn("WebRtcVad_Process((VadInst *)(intptr_t)handle, 16000, pcm, 320)", bridge)
        conversation = read(KT / "Conversation.kt")
        self.assertEqual(re.findall(r'\b[A-Z]+\((\d+), "[\d.]+ s"\)', conversation), ["2000", "2500", "3000"])
        self.assertIn("FRAME_BYTES = 640", conversation)
        self.assertIn("started && quietMs >= pause.ms", conversation)
        self.assertEqual(len(re.findall(r"Personality\.[A-Z]+ -> Delivery\(", conversation)), 5)
        live = read(KT / "Live.kt")
        self.assertIn("Native.freeVad(vad)", live)
        self.assertIn("if (auto && turn.complete) break", live)
        self.assertNotIn("PlaybackParams", live)
        self.assertIn("setSampleRate(rate)", live)
        native = read(MAIN / "cpp/agent.cpp")
        self.assertIn("in.stream = false", native)
        self.assertLess(native.index("if (!stop) continue;"), native.index("mtmd_helper_gen_audio_get_output("))
        model = read(KT / "AgentModel.kt")
        self.assertIn("personality.sample(choice.label)", model)
        self.assertIn("if (wav.isEmpty())", model)
        self.assertIn("replyPauseMs", model)
        for page in ("Library", "AgentScreen"):
            self.assertIn("PausePreference(vm)", read(KT / f"{page}.kt"))

    def test_recording_is_separate_from_live(self):
        model = read(KT / "AgentModel.kt")
        clip = model.split("fun recordClip()", 1)[1].split("fun chooseVoice", 1)[0]
        self.assertIn('origin = "recording"', clip)
        self.assertIn("audio.record(false, null)", clip)
        self.assertNotRegex(clip, r"Engine\.ask|send\(|talk\(|input\s*=")
        self.assertIn("audio.playRecording(wav)", model)
        self.assertIn("sources = parkedSources", model)
        flow = model.split("fun talk()", 1)[1]
        actions = ["listen(pack, ticket)", "respond(captions, live = true)", "speakReply(reply)", "while (handsFree"]
        positions = [flow.index(action) for action in actions]
        self.assertEqual(positions, sorted(positions))
        screen = read(KT / "AgentScreen.kt")
        self.assertIn("activity::recordClip", screen)
        self.assertIn("activity::startLive", screen)
        self.assertIn("if (vm.page == Page.LIVE) talk()", read(KT / "MainActivity.kt"))

    def test_tool_controls_and_search(self):
        tools = read(KT / "Tools.kt")
        entries = re.findall(r'ToolOption\("(\w+)",', tools)
        self.assertCountEqual(entries, "web research link browser read documents search compare calculate draft csv camera screen calendar message share".split())
        model = read(KT / "AgentModel.kt")
        self.assertIn('putStringSet("tools", enabledTools)', model)
        self.assertIn("Tools.plan(allowed)", model)
        self.assertIn('check(step.tool in planTools)', model)
        self.assertIn('step.tool !in planTools || step.tool !in Tools.external', model)
        self.assertIn('listOf("research", "web").filter(::enabled)', model)
        self.assertIn("ToolPreferences(vm)", read(KT / "Library.kt"))
        for file in ("Library", "DocumentPage", "Preferences"):
            self.assertIn("SearchField(", read(KT / f"{file}.kt"))

    def test_document_and_search_controls(self):
        model = read(KT / "AgentModel.kt")
        self.assertIn("history.save(file.id, file.json())", model)
        self.assertIn("if (busy || temporary) return", model)
        self.assertIn("change.applyTo(file)", read(KT / "DocumentPage.kt"))
        self.assertIn("require(current == file)", read(KT / "Documents.kt"))
        self.assertIn("requireComplete = true", model)
        self.assertIn("requireComplete", read(KT / "Models.kt"))
        self.assertIn("followRedirects(false)", read(KT / "Tools.kt"))
        self.assertNotIn("wikipedia.org", read(KT / "Tools.kt"))
        for host in ("www.bing.com", "lite.duckduckgo.com"):
            self.assertNotIn(host, read(KT / "ChatTools.kt"))
            self.assertNotIn(host, read(KT / "WorkPage.kt"))
            self.assertIn("https://" + host + "/", read(KT / "Tools.kt"))

    def test_sessions_and_background(self):
        model = read(KT / "AgentModel.kt")
        self.assertNotIn("uris.take(6)", model + read(KT / "MainActivity.kt"))
        self.assertNotIn("nMedia <= 2", read(MAIN / "cpp/agent.cpp"))
        for value in ("images.chunked(batchSize)", "contextHistory(history", "ReplyService.begin(app)",
                      "ReplyService.finish(app", "lastSave?.join()", "fun rename("):
            self.assertIn(value, model)
        self.assertIn("START_NOT_STICKY", read(KT / "ReplyService.kt"))
        self.assertIn("item.markdown()", read(KT / "Library.kt"))
        self.assertIn('optJSONArray("sources")', read(KT / "History.kt"))
        self.assertIn("addresses.all(::publicAddress)", read(KT / "Tools.kt"))

    def test_image_record_lifecycle(self):
        source = read(KT / "History.kt")
        statements = re.findall(r'@Query\("([^"]+)"\)', source)
        ids = next(q for q in statements if q.startswith("SELECT id") and "NOT LIKE" in q)
        browser_ids = next(q for q in statements if "LIKE 'browser:%'" in q)
        chunk = next(q for q in statements if q.startswith("SELECT substr"))
        delete = next(q for q in statements if q.startswith("DELETE") and "WHERE" in q)
        db = sqlite3.connect(":memory:")
        self.addCleanup(db.close)
        db.execute("CREATE TABLE Record(id TEXT PRIMARY KEY, updated INTEGER, encrypted BLOB)")
        records = ["chat", "chat2", "live:abc", "file:abc", "preferences", "browser:abc"]
        db.executemany("INSERT INTO Record VALUES (?, 1, X'01')", [(v,) for v in records])
        payload = bytes(range(256)) * 4097
        for i in range(1, 24):
            db.execute("INSERT INTO Record VALUES (?, 2, ?)", (f"image:chat:{i}", payload if i == 11 else b"jpeg"))
        db.execute("INSERT INTO Record VALUES ('image:chat2:1', 3, X'02')")
        self.assertCountEqual([row[0] for row in db.execute(ids)], records)
        self.assertEqual(list(db.execute(browser_ids, dict(limit=30, offset=0))), [("browser:abc",)])
        self.assertEqual(list(db.execute(browser_ids, dict(limit=30, offset=1))), [])
        result = bytearray()
        while len(result) < len(payload):
            part, = db.execute(chunk, dict(id="image:chat:11", start=len(result)+1)).fetchone()
            self.assertTrue(0 < len(part) <= 524288)
            result.extend(part)
        self.assertEqual(payload, result)
        db.execute(delete, dict(id="image:chat:1"))
        self.assertEqual(db.execute("SELECT COUNT(*) FROM Record WHERE id LIKE 'image:chat:%'").fetchone()[0], 22)
        db.execute(delete, dict(id="chat"))
        self.assertCountEqual([row[0] for row in db.execute("SELECT id FROM Record")], records[1:] + ["image:chat2:1"])
        self.assertIn("db.withTransaction", source)
        self.assertIn("cipher.doFinal(content)", source)
        self.assertIn('optJSONArray("images")', source)

    def test_omni_photo_progress_and_retention(self):
        model = read(KT / "AgentModel.kt")
        self.assertIn("temporary || additions.isEmpty()", model)
        self.assertIn("pendingImages = requestImages(question)", model)
        self.assertIn("inputsForRequest = inputs", model)
        self.assertIn("sources = sources.filterNot { it.media }", model)
        self.assertIn("vm.imagesFor(turn)", read(KT / "AgentScreen.kt"))
        self.assertIn('name = "Image $number"', model)
        self.assertIn('Reading photo ${offset + index} of ${images.size}', model)
        self.assertIn("onPhoto = reportPhoto(first - 1, batch.size)", model)
        self.assertIn("fun photo(index: Int)", read(KT / "Models.kt"))
        native = read(MAIN / "cpp/agent.cpp")
        self.assertIn('"photo", "(I)V"', native)
        self.assertIn("mtmd_helper_eval_chunk_single", native)
        self.assertIn("MTMD_INPUT_CHUNK_TYPE_IMAGE", native)
        self.assertIn("if (quick) 384", read(KT / "Tools.kt"))

    def test_link_review_and_fallback(self):
        tools = read(KT / "Tools.kt")
        query = tools.split("fun linkQuery(", 1)[1].split("internal fun matchingPages", 1)[0]
        self.assertIn("url.pathSegments", query)
        self.assertNotIn("url.query", query)
        self.assertNotIn("url.fragment", query)
        flow = tools.split("suspend fun resolveLink(", 1)[1].split("suspend fun lookup(", 1)[0]
        self.assertLess(flow.index('fetch("link", request.url)'), flow.index("fetch(engine, query)"))
        self.assertIn("matchingPages(request.url", flow)
        self.assertIn("catch (_: PrivateHost)", flow)
        self.assertIn("request.engines.all(::enabled)", read(KT / "AgentModel.kt"))
        self.assertIn("Tools.readResults(", read(KT / "AgentModel.kt"))
        self.assertIn("Tools.searchPages(step.arg, listOf(step.tool)", read(KT / "AgentModel.kt"))

    def test_chat_search_is_optional_and_reviewed(self):
        model = read(KT / "AgentModel.kt")
        screen = read(KT / "AgentScreen.kt")
        self.assertIn('getBoolean("chatSearch", false)', model)
        self.assertIn("Switch(vm.chatSearch", read(KT / "Preferences.kt"))
        self.assertIn("if (vm.page == Page.WORK && vm.pending.isBlank()) WorkLinks(vm)", screen)
        self.assertNotIn("webDialog", screen)
        self.assertNotIn("Search the web", screen)
        flow = model.split("private suspend fun chatEvidence", 1)[1].split("fun openFile", 1)[0]
        self.assertIn("engines.isEmpty() || (!work && (!chatSearch || temporary", flow)
        self.assertIn("gate.await()", model)
        self.assertLess(flow.index("reviewSearch(query, providers)"), flow.index("Tools.searchPages(query, providers"))
        self.assertIn('readPages = work && enabled("link")', flow)

    def test_work_uses_the_conversation_by_default(self):
        screen = read(KT / "AgentScreen.kt")
        model = read(KT / "AgentModel.kt")
        self.assertIn("WorkPage(vm, activity) else ChatPage(vm, activity)", screen)
        self.assertIn("AddLinkDialog(vm,", screen)
        self.assertIn("if (document != null || showPlan)", model)
        self.assertIn("respond(question, urls = urls)", model)
        self.assertIn("urls.isNotEmpty() -> readLinks(urls, question)", model)
        self.assertIn('json.optBoolean("work", false)', read(KT / "History.kt"))
        tools = read(KT / "Tools.kt")
        self.assertIn('pageRedirect(url, checkNotNull(r.header("Location")))', tools)
        self.assertIn('next.host.removePrefix("www.") == from.host.removePrefix("www.")', tools)
        self.assertIn("check(visited.add(url))", tools)
        self.assertIn("extractPage(doc, url)", tools)

    def test_reviewed_browser_handoff(self):
        model = read(KT / "AgentModel.kt")
        activity = read(KT / "MainActivity.kt")
        tools = read(KT / "Tools.kt")
        access = read(KT / "BrowserAccess.kt")
        self.assertNotIn("browser.launch(", activity)
        self.assertIn("packageManager.checkSignatures", access)
        self.assertIn("resolveContentProvider", access)
        self.assertNotIn("startActivity", access)
        self.assertIn('if (!enabled("browser") || !enabled("link")', model)
        self.assertIn("if (temporary) null else savedExcerpt(sessions, key)", model)
        self.assertLess(model.index("decide(BrowserReview(url, saved))"), model.index("app.openTab(key, document)"))
        self.assertIn("decide(BrowserReview(url, null, copy.text))", model)
        self.assertIn('if (e is PageDenied) reviewPage(request.url)', tools)
        self.assertIn("browserGate?.cancel()", model)
        self.assertIn("if (listingId(actual) != listing) return null", tools)

    def test_browser_chat_isolation(self):
        service = read(KT / "BrowserChatService.kt")
        history = read(KT / "History.kt")
        self.assertIn("getPackagesForUid(message.sendingUid)?.contains(BROWSER)", service)
        self.assertIn("if (temp) temporary = chat.copy", service)
        self.assertIn("else history.appendBrowser", service)
        self.assertIn('require(id.startsWith("browser:"))', history)
        self.assertIn("epoch == cleared", history)
        self.assertIn("current.turns == previous.turns", history)
        self.assertIn("if (value.id.startsWith(\"browser:\"))", read(KT / "AgentModel.kt"))
        for forbidden in ("history.load()", "startActivity", "Tools.lookup", "Tools.searchPages", "memoryEnabled"):
            self.assertNotIn(forbidden, service)

    def test_blocked_listings_and_local_page_copies(self):
        tools = read(KT / "Tools.kt")
        model = read(KT / "AgentModel.kt")
        self.assertIn("listingId(next) == listing", tools)
        self.assertIn("listingId(Tools.publicUrl(hit.url)) == id", tools)
        self.assertIn("approveListing = ::reviewSearch", model)
        resolve = tools.split("suspend fun resolveLink(", 1)[1].split("suspend fun lookup(", 1)[0]
        self.assertLess(resolve.index("approveListing(exact)"), resolve.index("fetch(engine, query)"))
        links = model.split("private suspend fun readLinks(", 1)[1].split("private suspend fun chatEvidence", 1)[0]
        self.assertLess(links.index("pageCopies[url]"), links.index("resolve(LinkRequest("))
        self.assertIn("pageCopies.clear()", model)
        self.assertIn("Paste page text", read(KT / "ChatTools.kt"))

    def test_optional_adreno_and_cpu_recovery(self):
        cmake = read(MAIN / "cpp/CMakeLists.txt")
        self.assertIn("GGML_OPENCL ON", cmake)
        self.assertIn("GGML_OPENCL_USE_ADRENO_KERNELS ON", cmake)
        loader = read(MAIN / "cpp/android_opencl.h")
        self.assertIn('dlopen("libOpenCL.so"', loader)
        self.assertIn("if (!platform) return CL_DEVICE_NOT_FOUND", loader)
        library = ET.parse(MAIN / "AndroidManifest.xml").find("application/uses-native-library")
        self.assertEqual(library.get(ANDROID + "required"), "false")
        native = read(MAIN / "cpp/agent.cpp")
        self.assertIn("mp.n_gpu_layers = device ? -1 : 0", native)
        self.assertIn("p.use_gpu = device && vision", native)
        model = read(KT / "Models.kt")
        self.assertIn("runModel(false)", model)
        self.assertIn('"gpuRecovery"', model)
        self.assertIn("interruptFor(tooHot)", model)
        self.assertIn('interruptFor("Android is low on memory', model)

    def test_session_continuity_and_token_counts(self):
        model = read(KT / "AgentModel.kt")
        self.assertIn("contextHistory(retained.turns", model)
        self.assertIn("contextHistory(session.turns", model)
        self.assertIn("sample.withHistory(original, recent)", model)
        self.assertIn("shorten(answer)", read(MAIN / "cpp/agent.cpp"))
        self.assertIn("turn.usage", read(KT / "AgentScreen.kt"))
        self.assertIn("row.optJSONArray(4)", read(KT / "History.kt"))
        self.assertIn("batch.chunked(2)", model)
        self.assertIn("if (!quick && prepared != null && !temporary)", model)

    def test_personalities(self):
        styles = read(KT / "Personality.kt")
        self.assertEqual(re.findall(r'^\s+[A-Z]+\("(\w+)",', styles, re.M),
                         ["Default", "Professional", "Cynical", "Efficient", "Friendly"])
        model = read(KT / "AgentModel.kt")
        self.assertIn('Personality.stored(app.prefs.getString("personality", null))', model)
        self.assertIn('putString("personality", value.name)', model)
        self.assertEqual(model.count("personality.conversationPrompt(system(), live)"), 1)
        self.assertIn("PersonalityPicker(vm)", read(KT / "Library.kt"))
        self.assertIn("PersonalityPicker(vm)", read(KT / "AgentScreen.kt"))

    def test_registration(self):
        registry = json.loads(read(ROOT / "apps.json"))
        app, = [a for a in registry["apps"] if a["Num"] == 22]
        self.assertEqual((app["Name"], app["Type"], app["Package"], app["SupportedAbis"]),
                         ("Agent", "native", "com.colibry.agent", ["arm64-v8a"]))
        self.assertTrue((APP / "releases/0.69.8+72.md").is_file())
        self.assertTrue((APP / "releases/0.71.0+73.md").is_file())
        self.assertTrue((APP / "releases/0.71.1+74.md").is_file())
        self.assertTrue((APP / "releases/0.71.2+75.md").is_file())
        self.assertTrue((APP / "releases/0.71.5+76.md").is_file())
        self.assertTrue((APP / "releases/0.71.6+77.md").is_file())
        self.assertTrue((APP / "releases/0.71.7+78.md").is_file())
        self.assertTrue((APP / "releases/0.71.8+79.md").is_file())
        self.assertTrue((APP / "releases/0.71.9+80.md").is_file())
        self.assertTrue((APP / "releases/0.72.0+81.md").is_file())
        self.assertTrue((APP / "releases/0.73.0+82.md").is_file())
        gradle = read(APP / "app/build.gradle.kts")
        for expected in ('applicationId = "com.colibry.agent"', 'minSdk = 31',
                         'include("arm64-v8a")', '?: 82', '?: "0.73.0"', 'buildConfig = true'):
            self.assertIn(expected, gradle)
        center = ROOT / "Colibry Center"
        phone = center / "android/app/src/main"
        self.assertIn(app, json.loads(read(phone / "assets/suite.json"))["apps"])
        self.assertTrue((center / "assets/icons/22.png").is_file())
        queries = ET.parse(phone / "AndroidManifest.xml").findall("queries/package")
        self.assertIn(app["Package"], [p.get(ANDROID + "name") for p in queries])
        wear = ROOT / "Colibry Center WearOS/app/src/main/assets/suite.json"
        self.assertNotIn(app["Package"], read(wear))

    def test_complete_revisions_and_hashes(self):
        plan = read(APP / "PLAN.md")
        models = read(KT / "Models.kt")
        packs = re.findall(r'Pack\("(\w+)", .*?"([a-f0-9]{40})", listOf\((.*?)\n    \)\)', models, re.S)
        self.assertEqual([p[0] for p in packs], ["text", "audio", "omni"])
        size = 0
        for (pack, revision, body), model in zip(packs, ("LFM3-1.7B", "LFM3-Audio-2B", "LFM3-Omni-2B")):
            self.assertIn(revision, plan)
            self.assertIn(f"https://huggingface.co/LiquidAI/{model}-GGUF", plan)
            files = re.findall(r'Weight\("([^"]+)", (\d+)L, "([a-f0-9]{64})"\)', body)
            expected = [model + "-Q4_K_M.gguf"]
            if pack != "text":
                expected += ["mmproj-" + expected[0]]
            self.assertEqual([f[0] for f in files], expected)
            for name, length, digest in files:
                self.assertIn(name, plan)
                self.assertIn(f"| {length} | `{digest}`", plan)
                size += int(length)
        self.assertEqual(size, 3_762_888_672)
        self.assertIn("$repo/resolve/$revision/${weight.name}", models)
        transfer = read(KT / "Transfers.kt")
        checks = ["for (file in pack.files)", "verify(file, part)", "Engine.ask(", "stage.renameTo(ready)", "change.commit()"]
        installation = transfer.split("private suspend fun installModel", 1)[1]
        positions = [installation.index(check) for check in checks]
        self.assertEqual(positions, sorted(positions))
        for check in ('"If-Range"', '"Content-Range"', '"SHA-256"', 'setUserInitiated(true)'):
            self.assertIn(check, transfer)

    def test_native_and_resources(self):
        for file in MAIN.rglob("*"):
            if file.is_file():
                self.assertNotRegex(file.name.lower(), r"^mmproj|\.gguf|\.onnx|\.part$")
                with file.open("rb") as stream:
                    self.assertNotEqual(stream.read(4), b"GGUF")
        cmake = read(MAIN / "cpp/CMakeLists.txt")
        self.assertIn("7b923e60af99239b876f33c192b736623ab573cf", cmake)
        self.assertEqual(len(re.findall(r"URL_HASH SHA256=[0-9a-f]{64}", cmake)), 4)
        self.assertIn("lib/arm64-v8a/libagent.so", read(ROOT / "release_helpers.ps1"))
        native = read(MAIN / "cpp/agent.cpp") + read(MAIN / "cpp/voices.c")
        kotlin = "\n".join(read(f) for f in KT.glob("*.kt"))
        methods = re.findall(r"external fun (\w+)\(", kotlin)
        self.assertCountEqual(methods, re.findall(r"Java_com_colibry_agent_Native_(\w+)\(", native))
        for name in re.findall(r'"([\w.-]+\.txt)"', read(KT / "Library.kt")):
            self.assertTrue((MAIN / "assets" / name).is_file(), name)
        for file in MAIN.rglob("*.xml"):
            ET.parse(file)
            for kind, name in re.findall(r"@(mipmap|drawable|xml)/(\w+)", read(file)):
                self.assertTrue(list((MAIN / "res").glob(f"{kind}*/{name}.*")), name)
        manifest = ET.parse(MAIN / "AndroidManifest.xml")
        application = manifest.find("application")
        self.assertEqual(application.get(ANDROID + "allowBackup"), "false")
        self.assertEqual(application.get(ANDROID + "usesCleartextTraffic"), "false")
        for node in application:
            if node.tag == "uses-native-library":
                self.assertEqual(node.get(ANDROID + "name"), "libOpenCL.so")
                self.assertEqual(node.get(ANDROID + "required"), "false")
                continue
            name = node.get(ANDROID + "name").removeprefix(".")
            self.assertIn(f"class {name} ", kotlin)
        for permission in manifest.findall("uses-permission"):
            self.assertNotRegex(permission.get(ANDROID + "name"), "MANAGE_EXTERNAL_STORAGE|SEND_SMS|WRITE_CALENDAR|READ_CONTACTS")


if __name__ == "__main__":
    unittest.main()
