# Colibry Agent · 0.73.0

Agent is app **22** in the [Colibry release workflow](../RELEASE.md). It targets
Android 12+ ARM64 phones, an 8 GB physical RAM tier, 10 GB of free internal
space for initial setup and a Snapdragon 8+ Gen 1 or equivalent. For voice and
vision, 12 GB of RAM is recommended.

## Setup

Select **Models**, choose a pack and review the download and license. Each
pack works independently. Downloads use pinned Hugging Face revisions.
All weights and projectors stay in the app's private model directory.

| Pack | Download | Use |
|---|---:|---|
| LFM 3 1.7B | 1.10 GB | Chat and text documents |
| LFM 3 Audio 2B | 1.27 GB | Text, speech and audio files; includes its audio projector |
| LFM 3 Omni 2B | 1.39 GB | Text, speech and images; includes its combined audio/vision projector |

Audio and Omni include native speech. No separate voice download is required.
Pause from Models or the download notification. Resume checks the server
validator; if the host cannot safely resume a file, Agent restarts that file.
Each file must pass size and SHA-256 checks before a test prompt and activation.
Repair requires space for both copies until the replacement succeeds.
Signed app updates supply new catalog revisions.

## Context and device tests

Tap the context size above the chat or open **Settings → Context & device
tests**. Auto targets 64K on phones with at least 10.5 GB of usable RAM
and 16K on smaller phones. It steps down when available RAM is low. A manual
choice is saved per model revision. Agent checks free RAM and heat again
before inference. A fixed window that fails those checks requires a smaller
selection or more free memory.

| Model | Available windows |
|---|---|
| Text | 4K, 8K, 16K, 32K, 64K, 128K, 192K, 256K |
| Audio and Omni | 4K through 128K |

128K means 128,000 tokens to match the voice models' limits. Other labels
use multiples of 1,024. The budget includes system instructions, history,
attachments and the reply. Older turns can leave the prompt while staying
in saved history. Voice transcription and native LFM synthesis use separate 4K windows.
Tap a reply's token count for its input, output and number of full prior exchanges.
Agent reconstructs each prompt from the current conversation and prioritizes the
latest exchange. Shortened and omitted turns are counted together. The meter
describes the final inference for that turn, excluding separate tool and photo passes.

On Snapdragon, open **Context & device → Compare CPU and Adreno** for the
installed pack. This runs the same short text prompt twice with a 4K context.
The speed report omits loading and the first eight generated tokens. **Auto**
starts text on CPU and prefers Adreno after a measured gain of at least 10%.
The result is specific to the model revision and OS build. It does not predict
startup time, long prompts or thermal throttling. Auto requests Adreno for
photo processing. Choose **CPU** or **Adreno** to override the preference.
Driver, memory and first-use crash checks still allow CPU fallback.

If a reply loops, Agent trims the repeated passage and can try one short
rewrite of a text reply using the same evidence. It never repeats an action
to do this. A partial reply shows its stop reason. **Continue reply** prepares
a follow-up you can edit and send. Review partial JSON before using it.

**Quick** allocates the selected window and generates a short reply.
**Fill** processes synthetic text up to the window less 24 response tokens.
Keep Agent open and stop if the phone heats up. The test reports time to
first token, generation speed, sampled app memory (PSS) and free RAM.
It measures capacity and speed. Long-range recall requires a separate
test with real documents. A test does not change the active preference.

## Using Agent

Choose **Settings → Personality** or use the selector in **Live**. Default
adapts to the conversation. Professional gives structured replies, Cynical
adds dry humor, Efficient gets straight to the answer, and Friendly uses a
warmer tone. The preference stays on this device and applies to the next
Chat or Live reply, including in temporary chats. The personality also shapes
wording and pauses for voice previews and spoken replies. Changing it
keeps your chosen voice, existing messages and Work documents.

Open **Settings → Tools → Manage** to search and switch individual tools
on or off. All 16 start enabled. Choices apply on this phone to new tasks
and pending steps in saved plans. Disabled steps can be replaced or skipped.
Turning off Documents hides the library and preserves your files. Turning
off file attachments also makes CSV comparison unavailable. Online queries
and handoffs to other apps still require confirmation.

Try **Calculate 15% of 240**, **Search my project for invoices** or
**Compare these CSV files** with two tables attached. A tool label opens the
evidence for the answer. Commands such as **Add event 2027-01-15 Checkup**
or **Create a CSV of these rows** open a reviewable Work plan. Explicit
**JSON only** requests use constrained decoding for an object or array.

- **Chat:** Attach multiple photos with Omni and up to six other inputs including one audio clip.
  Tap **Image 1**, **Image 2**, etc. to preview, mention or remove a photo.
  Sent photos appear on their request. Mention a saved photo by number to
  include it again, or ask about “all images”. For four or more
  photos, tap **Quick scan** to switch to **Detailed** for small text.
  Quick scan uses a 384-pixel maximum edge. Large sets use numbered batches
  and local notes. Progress counts photos across batches. Available memory and
  context still limit the size of a request.
  Saved Chat and Work sessions keep encrypted resized images for use with Omni.
  Clearing photos deletes this session's copies. Earlier replies, references
  and independent copies in other sessions remain. Temporary sessions store
  no photos in history. Live frames are discarded.
  PDF text, DOCX, Markdown, CSV and plain text are processed locally. Documents
  have a 12 MiB input limit and a 500,000-character extraction limit. PDFs
  support up to 120 pages with selectable text. For a scan, share a page image
  with Omni. Audio accepts WAV, MP3 and FLAC up to a minute; context limits
  can require shorter inputs. Select **Sources** to check excerpts.
- **Work:** Use the same conversation and composer as Chat. Add links with
  the link button, ask for research, calculate an expression or compare two
  attached CSV files. Open **+ → Multi-step task** for plans, project searches
  and reviewed Android actions. **Continue in Work** on a Chat answer starts
  a Work conversation and keeps a copy as an editable draft with sources. Check the
  numbers and dates before approving. For two invoices with one labeled
  currency total and one ISO due date per document, Agent can prepare a
  comparison directly from the source pages. For other formats, verify the
  proposed expressions against the excerpts. Online searches require approval.
  Calendar, messaging and sharing require a
  separate confirmation and completion in the receiving Android app.
- **Microphone:** Record a clip, then tap the checkmark to attach it or
  the cross to discard it. Listen before sending. With Audio or Omni you
  can send a clip alone in Chat or add an instruction. Clips stay in memory
  and are excluded from saved history.
- **Live:** Select Audio or Omni and tap **Live**. Once microphone access
  is granted, speak and pause. Agent waits for **2.5 seconds of quiet**
  after speech, answers aloud and listens again. Choose 2, 2.5 or 3 seconds
  under **Settings → Wait after speech** or while Live is paused. Continuing
  to speak resets the countdown. Tap the center while listening to send
  immediately. Local transcription, generation and playback add processing
  time after the pause. If no speech starts within 15 seconds, Live pauses.
  Tap the center during a reply to interrupt and speak. Pause to change
  the voice, personality or hands-free mode. Omni can take a camera
  preview or one consented screen snapshot. Use **Capture** in the notification
  within 30 seconds; **Stop** ends sharing. **End** clears the session.
  Live keeps pending Chat and Work attachments separate.

### Voices

In **Settings → Speaking voice**, tap play to preview each voice, then
tap a name to save it for Live and Chat read-aloud. Select Audio or Omni
to use Mira (default) or Rowan. These are the two native LFM speakers.
Short phrases play at their original sample rate and pitch once generated.
This can increase the delay before playback on slower phones. Text has no speech output.

### Working on a file

In **Work → Documents**, create a Markdown or CSV file, import the text of
an attachment, or continue from a chat reply or completed draft. Files
stay in the encrypted library across chats and app restarts. Up to 60,000
characters fit in a document. Imported text does not preserve PDF or DOCX
layout. The source file stays unchanged.

Type an instruction in the composer to rewrite, append or replace selected
text. Check the proposal and choose **Apply to file** to update the same
document. Save manual edits before requesting another change. The file menu
offers the current and three previous versions, export, delete and use in
Chat. Temporary chats have no persistent document editor.

### Web search

Chat defaults to offline. Enable **Settings → Web search in Chat** to let
the local model suggest a public query for changing or uncertain facts.
Review the keywords before sending them. Chat uses search excerpts only.
Temporary Chat, Live and messages with local attachments skip this lookup.

In Work, tap the link button and attach a public URL, or paste it into the
message. Repeat to add another. Sending reads the pages together with the
task's photos and documents. Work can also propose searches for review.
Approved conversational searches query enabled providers (DuckDuckGo and Bing).
**Search Bing for …** or **Search DuckDuckGo for …** selects just that provider.
The review shows the destination and terms. **Do not search** keeps the
request offline; Work can still use the text you pasted for an attached link.
In a plan, each approved search uses the named provider. With page reading
enabled, Work checks up to three public results. Websites see
your IP address. Search providers receive the approved search terms.

Direct reading checks up to 80,000 characters for relevant passages and
selects up to 12,000 per supplied page, within the context budget. It supports
HTML, XHTML, Markdown and plain text. The site sees your IP address and the
requested path and query. Work follows up to four HTTPS redirects within the
same host (including its www alias). Local addresses, credentials and custom
ports are blocked. For mobile.de car listings only, a redirect can also
switch between the main, www, m and suchen hosts for the same listing ID.
For HTTP 403 or a browser check, Work stays in Agent. It can reuse the most
recent approved excerpt for the exact URL or mobile.de listing, labeled with
its capture time. If a matching regular tab is still loaded in Colibry Browser
0.96.2 or later, choose **Review tab → Use text** in Agent to use a fresh copy.
When both are available, **Use saved** skips the tab read. Temporary Work
skips saved copies. Work continues locally with the original question and
attachments. It never navigates Browser to a blocked page.

From a regular HTTPS tab choose **Menu → Ask Agent** to ask and follow up in
Browser. The panel requires LFM 3 Omni 2B installed and runs without personal memory,
external tools or web search. Saved chats and dated page excerpts live in
encrypted Agent history. Reopen them in either app. Continuing in Agent creates
a personal Work conversation so future Agent messages stay private to Agent.
Temporary panel chats disappear on close. Both apps must share a signing
certificate. Enable **Read a link** and **Browser-assisted reading** under
**Settings → Tools → Manage**.

If Browser is unavailable or skipped, Work tries enabled engines in order, stopping
at the first matching results and checking related pages on the same host.
Search normally uses the domain and path terms, excluding URL parameters and
fragments. For mobile.de details, Work asks before sending the numeric listing ID
to search providers and accepts only results for that ID.
For blocked pages, tap the attached link or **Add a link → Open in browser**,
then paste the visible text into the link dialog. Work uses that copy locally,
labels its source and skips network lookup for that link on this request.
Check links for private information before sending. Search excerpts are labeled and
may describe related pages on the same site.

### Sessions

Chat and Work use a foreground service while generating. Switching apps keeps
the request running. Allow notifications for a generic completion alert.
Closing Agent, force-stopping it or Android terminating the process can interrupt
the request. Live and microphone recording pause when you leave.

History lets you rename and export saved Chat, Work and Live sessions as
plaintext Markdown with retained sources. Work saves plans, completed steps
and drafts. Long chats use local excerpts selected for the current question
alongside recent turns. This can miss details; exports retain the original turns.

Saved conversations, source excerpts, drafts and project instructions are
encrypted with an Android Keystore key. Each Live conversation saves completed
turns as a separate transcript unless Live history is off or the chat is temporary.
Live audio and snapshots are excluded. Sending a Live turn to Work places the text in the composer for review.
Private memory can be disabled without deleting saved notes or project instructions.
Import UTF-8 text, Markdown or JSON memory lists and review before saving.
Exports contain personal notes as plain text. Models shows loading, active,
idle and unloaded states. Unloading releases the model without deleting its files.
Reselect original documents and audio after reopening a session. Markdown
exports include image labels and omit binary data. Exports, the clipboard,
system pickers, the speech engine and receiving apps have their own privacy
settings. Deleting a pack leaves history intact unless you also request erasure.

## Verification status

On Windows, CMake stores KleidiAI sources and build files under
`%USERPROFILE%\.colibry\kai\<id>` to keep Ninja paths short. Each Android
build directory has its own ID.

Source checks: `python -B test-tools/test_agent.py`, `./validate_apps.ps1`
and `./build_all.ps1 -Selection 22 -ValidateOnly` from the suite root.
The [implementation plan](PLAN.md) lists the pinned revisions and physical
device checks. No device performance data has been collected. The ARM probe
reports raw timing; chips other than the reference remain unqualified.
Model speech is a beta feature pending device playback and interruption
tests. Adreno acceleration and hands-free turn detection also need on-device
checks. Replies stay visible if speech is unavailable.
