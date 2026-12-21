package com.colibry.agent

import org.junit.Assert.*
import org.junit.Test
import androidx.compose.ui.text.TextRange
import java.time.LocalDate

class ToolsTest {
    @Test fun repetitionDetectionKeepsOneCopyAndIgnoresOrdinaryLists() {
        val line = "The answer is already complete and has no further qualifications.\n"
        assertNull(repeatedTail(line.repeat(2)))
        assertEquals(line.length, repeatedTail(line.repeat(3)))
        assertEquals(6, repeatedTail("Again ".repeat(9)))
        assertNull(repeatedTail((1..80).joinToString("\n") { "$it. Example number $it" }))
        assertNull(repeatedTail("Table heading\n" + "-".repeat(90)))
        val partial = InferenceStats(4096, 70, 40, 0, stopReason = "Time limit reached")
        assertTrue(partial.withHistory(emptyList(), emptyList()).label.contains("Time limit reached"))
    }

    @Test fun autoRequiresMeasuredTextWinAndRespectsOverrides() {
        assertFalse(gpuWon(10.0, 10.9))
        assertTrue(gpuWon(10.0, 11.0))
        assertFalse(gpuWon(0.0, 12.0))
        assertFalse(preferGpu(BackendMode.AUTO, false, false))
        assertTrue(preferGpu(BackendMode.AUTO, true, false))
        assertTrue(preferGpu(BackendMode.AUTO, false, true))
        assertFalse(preferGpu(BackendMode.CPU, true, true))
        assertTrue(preferGpu(BackendMode.GPU, false, false))
    }

    @Test fun explicitCommandsAreScopedToTheCurrentRequest() {
        assertEquals(Step("calendar", "2027-01-15 Checkup"), requestedStep("Add event 2027-01-15 Checkup"))
        assertEquals(Step("search", "invoices"), requestedStep("Search my project for invoices"))
        assertEquals("csv", requestedStep("Create a CSV of the totals")?.tool)
        assertNull(requestedStep("Explain why the note says 'send a message'"))
        assertNull(requestedStep("Calendar apps for Android"))
        assertTrue(needsInvoicePlan("Compare two invoices and calculate the total"))
        assertTrue(localWritingRequest("Rewrite my letter"))
        assertFalse(localWritingRequest("Write a report using the latest prices"))
        assertEquals("(15 / 100) * 240", calculation("Calculate 15% of 240"))
        assertEquals("9 * 8", calculation("Cât face 9 × 8?"))
        assertNull(calculation("2027-01-15"))
        assertTrue(compareRequested("Which rows changed?"))
        assertEquals("Calculator · 1 web source", toolSummary(listOf("Calculator: 2", "[Web 1] Source")))
    }

    @Test fun lookupRequiresAnEnabledDestinationAndPublicQuery() {
        val all = listOf("research", "web")
        assertEquals(listOf("web"), requestedProviders("Search Bing for planets", all))
        assertEquals("planets", searchTerms("Search Bing for planets"))
        assertTrue(requestedProviders("Search DuckDuckGo for planets", listOf("web")).isEmpty())
        assertTrue(requestedProviders("Do not search for the latest rates", all).isEmpty())
        assertNull(searchTerms("Search for my password"))
        assertFalse(asksForResearch("Without internet, summarize today's notes"))
        assertTrue(asksForResearch("Caută online prețuri"))
    }

    @Test fun grammarsAreRestrictedToRequestedOutput() {
        val grammar = Tools.planGrammar(listOf("draft", "calculate"))
        assertTrue(grammar.contains("\"calculate\""))
        assertFalse(grammar.contains("\"web\""))
        assertTrue(runCatching { Tools.planGrammar(listOf("madeUp")) }.isFailure)
        assertNull(replyGrammar("Explain the JSON notation"))
        assertTrue(replyGrammar("Return only JSON arrays. JSON array please.")!!.startsWith("root ::= array"))
    }

    @Test fun oversizedLastExchangeRetainsRequestAndConclusion() {
        val original = listOf(Turn("Earlier", "Old"), Turn("Keep prices in EUR", "Choice A " + "x".repeat(9000) + " EUR 42"))
        val recent = contextHistory(original, "Make it shorter", 1536)
        assertEquals("Keep prices in EUR", recent.single().question)
        assertTrue(recent.single().answer.startsWith("Choice A"))
        assertTrue(recent.single().answer.endsWith("EUR 42"))
        val usage = InferenceStats(4096, 630, 21, 0).withHistory(original, recent)
        assertEquals(0, usage.previous)
        assertEquals(2, usage.omitted)
        assertEquals(1, InferenceStats(4096, 601, 35, 1).withHistory(original, original).previous)
        assertEquals(listOf("system", "Earlier", "Old", "Why?"),
            conversationMessages("system", original.take(1), "Why?"))
    }

    @Test fun reviewUsesAvailableInputsAndKeepsDistinctProviders() {
        val bing = Step("web", "weather")
        val duck = Step("research", "weather")
        assertEquals(listOf(bing, duck), Tools.reviewedPlan(listOf(bing, bing, duck), Tools.names, false, 0))
        assertNull(Tools.reviewedPlan(listOf(duck), listOf("web"), false, 0))
        assertNull(Tools.reviewedPlan(listOf(Step("compare", "rows")), Tools.names, true, 1))
        assertEquals("9 * 8", calculation("What is 9 * 8?"))
        assertNull(calculation("Compare plans 1 and 2"))
        assertTrue(refersBack("Make it shorter"))
        assertEquals(setOf(2), referencedImages("Photo 2", listOf(SavedImage(2, "read").source("a"))))
    }

    @Test fun followUpPlanCarriesTheLastDraftOnce() {
        val plan = Session(task = "Compare", draft = "Photo 1 is sharper", sources = listOf("Image 1"))
        val turns = plan.turnsWithDraft()
        assertEquals("Photo 1 is sharper", turns.single().answer)
        assertEquals(listOf("Attachment: Image 1"), turns.single().refs)
        assertEquals(turns, plan.copy(turns = turns).turnsWithDraft())
    }

    @Test fun siteParsingAndRedirectPolicy() {
        val url = Tools.publicUrl("https://example.org/news/page")
        assertEquals("https://example.org/news/update", pageRedirect(url, "update#intro").toString())
        assertEquals("https://www.example.org/story", pageRedirect(url, "//www.example.org/story").toString())
        for (next in listOf("http://example.org/", "//other.example.org/", "//127.0.0.1/", "//user@example.org/")) {
            assertThrows(IllegalArgumentException::class.java) { pageRedirect(url, next) }
        }
        assertEquals("https://example.org/path", workUrl("http://example.org/path#top"))
        val doc = org.jsoup.Jsoup.parse("""<title>Report</title><nav>ignore</nav><main>
            <h1>Summary</h1><p>Results from our sample</p><table><tr><th>Month</th><th>Total</th></tr>
            <tr><td>June</td><td>352</td></tr></table><script>hidden</script></main>""")
        val page = extractPage(doc, url)
        assertTrue(page.snippet.contains("June | 352"))
        assertFalse(page.snippet.contains("ignore") || page.snippet.contains("hidden"))
        val text = "Introduction\n" + "more text ".repeat(2000) + "Zirconium 352"
        assertTrue(relevantText(text, "zirconium", 2600).contains("Zirconium 352"))
    }

    @Test fun chatRoutingAndLinkAttachments() {
        assertNull(proposedQuery("hello", "LOCAL"))
        assertNull(proposedQuery("my password is private", "SEARCH: password"))
        assertNull(proposedQuery("Who won?", "SEARCH: https://example.org"))
        assertEquals("cup scores", proposedQuery("Who won?", "SEARCH: cup scores"))
        assertEquals(listOf("https://a.org", "https://www.b.org"), pastedLinks("https://a.org, www.b.org. https://a.org"))
        assertEquals("https://example.org/path", workUrl("example.org/path"))
        assertEquals(setOf(1), referencedImages("Image 1", listOf(SavedImage(1, "read").source("a"))))
    }

    @Test fun workReadsResultsAndLabelsFailures() = kotlinx.coroutines.runBlocking {
        val hits = (1..5).map { WebHit("Lunar data", "https://source$it.org/", "excerpt") }
        val calls = mutableListOf<String>()
        val fetch: suspend (String, String) -> List<WebHit> = { tool, arg ->
            calls += tool
            when (tool) {
                "web" -> error("Unavailable")
                "link" -> {
                    if (arg == hits.first().url) error("Blocked")
                    listOf(WebHit("Lunar data", arg, "measurements"))
                }
                else -> hits + hits
            }
        }
        val engines = listOf("research", "web")
        val excerpts = Tools.searchPages("lunar", engines, false, fetch)
        assertTrue("link" !in calls)
        assertEquals(4, excerpts.size)
        val pages = Tools.searchPages("lunar", engines, true, fetch)
        assertEquals(3, calls.count { it == "link" })
        assertTrue(pages.first().snippet.startsWith("Search excerpt only"))
        assertTrue(pages.last().snippet.contains("Page text: measurements"))
        assertTrue(webEvidence(pages, 3000, 3).first().startsWith("[Web 4]"))
    }

    @Test fun numberedPhotosAndFollowUps() {
        val images = (1..23).map { SavedImage(it, "read").source("chat") }
        assertEquals("Image 11", images[10].name)
        assertEquals("image:chat:11", images[10].savedKey)
        assertEquals(setOf(11), referencedImages("Describe Image 11", images))
        assertEquals(setOf(1, 12), referencedImages("Compare image 1 and Image 12", images))
        assertEquals(setOf(3, 5), referencedImages("Images 3 and 5", images))
        assertNull(referencedImages("Compare all to Image 2", images))
        assertNull(referencedImages("Image 1 through 5", images))
        assertNull(referencedImages("Describe these photos", images))
        for (capacity in contextTiers) for (quick in listOf(true, false)) {
            val size = photoBatchSize(capacity, quick)
            assertTrue(size in 2..16)
            val progress = images.chunked(size).flatMapIndexed { i, batch ->
                (1..batch.size).map { i * size + it }
            }
            assertEquals((1..23).toList(), progress)
        }
    }

    @Test fun reviewedLinkHandlesBlockedPageAndUnrelatedResults() = kotlinx.coroutines.runBlocking {
        val url = "https://example.org/news/local-model?token=private#hidden"
        assertEquals(url, pastedLink("Summarize ($url)."))
        assertEquals("site:example.org news local model", linkQuery(url))
        val calls = mutableListOf<String>()
        val expected = WebHit("Story", "https://example.org/news/local-model", "Excerpt")
        val request = LinkRequest(url, true, listOf("research", "web"))
        val result = Tools.resolveLink(request, fetch = { provider, query ->
            calls += provider
            if (provider == "link") error("HTTP 403")
            assertEquals("site:example.org news local model", query)
            if (provider == "research") listOf(WebHit("Unrelated", "https://example.org.evil.com/", ""))
            else listOf(expected)
        })
        assertEquals(listOf("link", "research", "web"), calls)
        assertEquals(expected.url, result.hits.single().url)
        assertTrue(result.hits.single().snippet.contains("search excerpt only"))
        calls.clear()
        Tools.resolveLink(request, fetch = { provider, _ -> calls += provider; listOf(expected) })
        assertEquals(listOf("link"), calls)
        calls.clear()
        Tools.resolveLink(request.copy(direct = false), fetch = { provider, _ -> calls += provider; listOf(expected) })
        assertEquals(listOf("research"), calls)
    }

    @Test fun onlyReuseMatchingExcerptsFromTheNewestCapture() {
        val first = pageKey("https://example.org/a?id=1")
        val other = pageKey("https://example.org/a?id=2")
        assertNotEquals(first, other)
        assertNotEquals(first, pageKey("https://example.org/a"))
        assertEquals(pageKey("https://m.mobile.de/fahrzeuge/details.html?id=38495518502752"),
            pageKey("https://suchen.mobile.de/auto-inserat/car/38495518502752.html"))
        val chat = Session(turns = listOf(Turn("Q", "A", approved = listOf(
            ApprovedPage(first, 1, "old"), ApprovedPage(other, 3, "different"),
            ApprovedPage(first, 2, "price"), ApprovedPage(first, 2, "mileage")))))
        assertEquals("price\nmileage", savedExcerpt(listOf(chat), first)?.excerpt)
        assertNull(savedExcerpt(emptyList(), first))
    }

    @Test fun approvedBrowserResultPrecedesSearchAndMustMatch() = kotlinx.coroutines.runBlocking {
        val url = "https://m.mobile.de/fahrzeuge/details.html?id=38495518502752"
        val matching = "https://suchen.mobile.de/auto-inserat/example/38495518502752.html"
        val text = "Mileage: 12500 km"
        assertEquals(text, browserPage(matching, text, url)?.text)
        assertEquals(null, browserPage(matching.replace("38495518502752", "123456"), text, url))
        assertEquals(null, browserPage("https://m.mobile.de/", text, url))
        assertEquals(null, browserPage("https://example.org/a", text, "https://example.org/b"))
        assertEquals(null, browserPage("https://example.org/a", "a".repeat(80001)))
        assertEquals(null, browserPage("https://localhost/", text))
        val calls = mutableListOf<String>()
        val result = Tools.resolveLink(LinkRequest(url, true, listOf("web")), fetch = { provider, _ ->
            calls += provider
            throw PageDenied("HTTP 403")
        }, reviewPage = { requested ->
            assertEquals(url, requested)
            calls += "review"
            WebHit("Colibry Browser", matching, text)
        })
        assertEquals(listOf("link", "review"), calls)
        assertEquals("browser", result.provider)
        assertEquals(text, result.hits.single().snippet)
    }

    @Test fun blockedCarListingRequiresApprovalAndAnExactId() = kotlinx.coroutines.runBlocking {
        val id = "38495518502752"
        val url = "https://m.mobile.de/fahrzeuge/details.html?id=$id&tracking=private"
        val original = Tools.publicUrl(url)
        val alternate = "https://suchen.mobile.de/auto-inserat/example/$id.html"
        assertEquals(alternate, pageRedirect(original, alternate).toString())
        assertTrue(runCatching { pageRedirect(original, "/") }.isFailure)
        assertTrue(runCatching { pageRedirect(original, alternate.replace(id, "123456")) }.isFailure)
        assertTrue(runCatching { pageRedirect(original, alternate.replace("mobile.de", "mobile.de.example.org")) }.isFailure)
        val request = LinkRequest(url, true, listOf("research", "web"))
        val calls = mutableListOf<String>()
        val fetch: suspend (String, String) -> List<WebHit> = { provider, query ->
            calls += provider
            if (provider == "link") throw PageDenied("The site declined direct reading (HTTP 403).")
            assertEquals("site:mobile.de \"$id\"", query)
            if (provider == "research") listOf(WebHit("Other car", url.replace(id, "123456"), id))
            else listOf(WebHit("Matching car", alternate, "Excerpt"))
        }
        assertTrue(runCatching { Tools.resolveLink(request, fetch) }.isFailure)
        assertEquals(listOf("link"), calls)
        calls.clear()
        val result = Tools.resolveLink(request, fetch, approveListing = { query ->
            calls += "approval"
            query == "site:mobile.de \"$id\""
        }, reviewPage = {
            calls += "no approved page"
            null
        })
        assertEquals(listOf("link", "no approved page", "approval", "research", "web"), calls)
        assertEquals(alternate, result.hits.single().url)
    }

    @Test fun historyKeepsOriginalsAndSelectsRelevantExcerpts() {
        val turns = List(100) { Turn("Question $it", if (it == 9) "Blue sapphire" else "answer ".repeat(100)) }
        val compact = contextHistory(turns, "sapphire", 4096)
        assertTrue(compact.size < turns.size)
        assertTrue(compact.first().answer.contains("Blue sapphire"))
        assertEquals(turns.last(), compact.last())
        val session = Session(turns = turns, name = "Review", task = "Compare",
            sources = listOf("https://example.org"), steps = listOf(Step("draft", "Write it", "Complete")))
        val export = session.markdown()
        assertTrue(export.startsWith("# Review"))
        assertTrue(export.contains("Question 52") && export.contains("https://example.org") && export.contains("Complete"))
    }

    @Test fun directLinksAndDuckResults() {
        val html = """<table><tr><td><a class="result-link" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fexample.org%2F">Example</a></td></tr>
            <tr><td class="result-snippet">Evidence</td></tr></table>"""
        assertEquals(WebHit("Example", "https://example.org/", "Evidence"), parseDuck(html).single())
        for (url in listOf("http://example.org", "https://user@example.org", "https://127.0.0.1", "https://server.local")) {
            assertThrows(IllegalArgumentException::class.java) { Tools.validate(Step("link", url)) }
        }
        assertFalse(publicAddress(java.net.InetAddress.getByName("192.168.1.1")))
        assertFalse(publicAddress(java.net.InetAddress.getByName("::1")))
    }
    @Test fun liveWaitsForSpeechAndRestartsTheSilenceTimer() {
        assertEquals(2500, ReplyPause.stored(-1).ms)
        for (pause in ReplyPause.entries) {
            val detector = TurnDetector(pause)
            fun frames(count: Int, speech: Boolean) = repeat(count) { detector.accept(speech) }
            frames(120, false)
            frames(2, true)
            frames(150, false)
            assertFalse(detector.started)
            assertFalse(detector.complete)
            frames(10, true)
            assertTrue(detector.started)
            frames(pause.ms / 20 - 1, false)
            assertFalse(detector.complete)
            frames(4, true)
            assertEquals(0, detector.quietMs)
            frames(pause.ms / 20, false)
            assertTrue(detector.complete)
            assertFalse(detector.idle)
        }
        val idle = TurnDetector(ReplyPause.NATURAL)
        repeat(750) { idle.accept(false) }
        assertTrue(idle.idle)
        assertFalse(idle.complete)
    }

    @Test fun deliveryFollowsPersonalityAndPunctuation() {
        assertEquals(5, Personality.entries.map { it.delivery }.distinct().size)
        val pieces = spokenPhrases("Dr. Lee paid 3.50. Ready? Great!", Personality.FRIENDLY)
        assertEquals(listOf("Dr. Lee paid 3.50.", "Ready?", "Great!"), pieces.map { it.text })
        assertEquals(Personality.FRIENDLY.delivery, pieces[0].delivery)
        assertTrue(pieces[1].delivery.pauseMs > pieces[0].delivery.pauseMs)
        assertTrue(pieces[2].delivery.pauseMs > pieces[0].delivery.pauseMs)
        assertTrue(Personality.EFFICIENT.delivery.pauseMs < Personality.PROFESSIONAL.delivery.pauseMs)
        assertEquals("See details.", spokenPhrases("See [details](https://example.org).", Personality.DEFAULT).single().text)
        assertTrue(spokenPhrases("a".repeat(900), Personality.DEFAULT).all { it.text.length <= 96 })
        val longText = "a".repeat(95) + "🙂" + "b".repeat(80)
        val phrases = spokenPhrases(longText, Personality.DEFAULT)
        assertTrue(phrases.all { it.text.length <= 96 && !it.text.last().isHighSurrogate() })
        assertEquals(longText, phrases.joinToString("") { it.text })
    }

    @Test fun voicesHaveStableIds() {
        assertEquals(listOf(AgentVoice.ECHO, AgentVoice.RIVER), AgentVoice.entries.toList())
        val style = Personality.FRIENDLY
        val sample = "Hello! How are you?"
        assertEquals(sample, neuralPhrases(spokenPhrases(sample, style), style).single().text)
        assertTrue(neuralPhrases(spokenPhrases("$sample ".repeat(30), style), style).all { it.text.length <= 96 })
        assertEquals(AgentVoice.ECHO, AgentVoice.stored(null))
        assertEquals(AgentVoice.ECHO, AgentVoice.stored("legacy"))
        for (voice in AgentVoice.entries) assertEquals(voice, AgentVoice.stored(voice.name))
    }

    @Test fun memoryNotesAndLiveTitles() {
        assertEquals("Use metric units", readMemory("\uFEFFUse metric units\n".byteInputStream()))
        assertTrue(runCatching { readMemory("a".repeat(MEMORY_LIMIT + 1).byteInputStream()) }.isFailure)
        val live = Session(id = "live:abc", turns = listOf(Turn("My question", "My answer")))
        assertTrue(live.matches("live"))
        assertTrue(live.matches("my answer"))
        assertEquals("Live · My question", live.title)
    }

    @Test fun onlyEnabledToolsAppearInPlans() {
        assertEquals(Tools.names, Tools.available(Tools.defaults, false))
        assertTrue(Tools.available(emptySet(), false).isEmpty())
        assertFalse("search" in Tools.available(Tools.defaults, true))
        assertFalse("compare" in Tools.available(Tools.defaults - "read", false))
        val local = Tools.available(Tools.defaults - Tools.external, false)
        val prompt = Tools.plan(local)
        for (name in Tools.external) assertFalse(prompt.contains("$name ("))
        assertTrue(prompt.contains("calculate ("))
        assertThrows(IllegalArgumentException::class.java) { Tools.plan(emptyList()) }
    }

    @Test fun historySearchIncludesReferencesAndSteps() {
        val session = Session(turns = listOf(Turn("Hello", "Hi", listOf("Source: guide.pdf"))),
            steps = listOf(Step("calculate", "2+2", "Answer: four")))
        assertTrue(session.matches("GUIDE"))
        assertTrue(session.matches("four"))
        assertTrue(session.matches("personal"))
        assertFalse(session.matches("unknown"))
    }

    @Test fun conversationStylesPreserveChatAndVoiceRequirements() {
        assertEquals(Personality.DEFAULT, Personality.stored(null))
        assertEquals(Personality.DEFAULT, Personality.stored("unknown"))
        val base = "Cite sources."
        assertTrue(Personality.DEFAULT.conversationPrompt(base, true).contains("short spoken sentences"))
        for (live in listOf(false, true)) {
            val prompts = Personality.entries.map { style ->
                assertEquals(style, Personality.stored(style.name))
                style.conversationPrompt(base, live)
            }
            assertEquals(5, prompts.distinct().size)
            assertTrue(prompts.all { it.startsWith(base) && it.contains(if (live) "spoken sentences" else "Cite web snippets") })
        }
    }

    @Test fun contextPolicyRespectsModelAndAvailableMemory() {
        val text = catalog.single { it.id == "text" }
        assertEquals(262144, text.maxContext)
        assertEquals(listOf("4K","8K","16K","32K","64K","128K","192K","256K"), contextTiers.map { it.contextLabel() })
        assertEquals(65536, autoContext(12 * GB, 5 * GB, text))
        assertEquals(65536, autoContext(16 * GB, 9 * GB, text))
        assertEquals(32768, autoContext(12 * GB, contextReserve(65536, false) - 1, text))
        assertEquals(16384, autoContext(8 * GB, 4 * GB, text))
        for (pack in catalog.filter { it.audio }) {
            assertEquals(128000, pack.maxContext)
            assertEquals(4096, autoContext(16 * GB, contextReserve(4096, true), pack))
        }
        assertTrue(contextReserve(262144, false) > Int.MAX_VALUE.toLong())
    }

    @Test fun selectedEditKeepsIdentityAndSurroundingText() {
        val doc = Document("Notes.md", "Project", emptyList()).revise("Start short end", "Created")
        val range = editRange(EditScope.SELECTION, doc.current.body, TextRange(11, 6))
        val change = DocumentChange(doc, range, "longer", "Explain", listOf("Source"))
        val edited = change.applyTo(doc)
        assertEquals(doc.id, edited.id)
        assertEquals("Start longer end", edited.current.body)
        assertEquals(doc.current, edited.versions[1])
        assertThrows(IllegalArgumentException::class.java) { change.applyTo(edited) }
        assertThrows(IllegalArgumentException::class.java) { editRange(EditScope.SELECTION, "a", TextRange.Zero) }
        val append = editRange(EditScope.APPEND, edited.current.body, TextRange.Zero)
        assertEquals("Start longer end!", DocumentChange(edited, append, "!", "Append", emptyList()).applyTo(edited).current.body)
        assertEquals(4, (1..10).fold(edited) { file, i -> file.revise("v$i", "Edit") }.versions.size)
        assertThrows(IllegalArgumentException::class.java) { doc.revise("a".repeat(DOC_LIMIT + 1), "Too long") }
    }

    @Test fun webResultsOnlyKeepDistinctHttpsLinks() {
        val urls = listOf("https://example.org/a", "https://example.org/a", "http://example.org/",
            "javascript:alert(1)", "https://user:pass@example.org", "https://example.org/b")
        val results = parseWeb("<rss><channel>" + urls.joinToString("") {
            "<item><title>A</title><link>$it</link><description>Text</description></item>"
        } + "</channel></rss>")
        assertEquals(listOf(urls.first(), urls.last()), results.map { it.url })
        assertTrue("web" in Tools.external)
        assertThrows(IllegalArgumentException::class.java) { Tools.validate(Step("web", "x".repeat(161))) }
        assertThrows(IllegalArgumentException::class.java) { Tools.validate(Step("web", "a\nb")) }
    }

    @Test fun calculatorRejectsCodeAndBadInput() {
        assertEquals("(17.50 + 21.00) * 2 = 77", Tools.calculate("(17.50 + 21.00) * 2"))
        for (invalid in listOf("1/0", "1 5", "1;send()", "1+2)", "2".repeat(201))) {
            assertTrue(runCatching { Tools.validate(Step("calculate", invalid)) }.isFailure)
        }
        assertThrows(IllegalArgumentException::class.java) { Tools.validate(Step("delete", "files")) }
    }

    @Test fun quotedRowsAreNotSplitAtNewlines() {
        val rows = csvRows("id,notes\r\n1,\"a,b\nc\"\r\n1,\"a,b\nc\"\n2,\"a\"\"b\"")
        assertEquals(2, rows[listOf("1", "a,b\nc")])
        assertEquals(1, rows[listOf("2", "a\"b")])
        assertThrows(IllegalArgumentException::class.java) { csvRows("1,\"incomplete") }
    }

    @Test fun earlierDueDateAndSourcePages() {
        val a = Source("A.pdf", listOf("Cover", "Total: EUR 12.30\nDue date: 2027-01-10"))
        val b = Source("B.pdf", listOf("Amount due: EUR 5,22\nDue: 2027-01-04"))
        val task = "Compare these invoices and remind me before the earlier due date."
        val steps = requireNotNull(invoicePlan(task, listOf(a, b)))
        assertTrue(steps.first().result.contains("A.pdf · p.2"))
        assertTrue(steps.first().result.contains("B.pdf · p.1"))
        assertEquals("12.30 + 5.22 = 17.52", Tools.calculate(steps[1].arg))
        assertEquals(LocalDate.of(2027, 1, 3), eventDraft(steps.last().arg).date)
        assertTrue(steps.last().tool in Tools.external)
        assertNull(invoicePlan(task, listOf(a, b.copy(pages = listOf("Total: USD 5\nDue: 2027-01-04")))))
        assertNull(invoicePlan(task, listOf(a, b.copy(pages = b.pages + "Total: EUR 6"))))
        assertThrows(IllegalArgumentException::class.java) { eventDraft("2027-02-29 Pay") }
    }
}
