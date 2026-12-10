# ADR 0002: speech data and privacy

Status: **accepted** (2026-12-09; proposed 2026-12-07). Written from the brain's code and README
as they are on `main` after PR #4 and in PR #5; the per-place settings are described from the
thesis constraints, not from an agreement with any host, which does not exist yet. The changes
under Consequences are on `main` since 2026-12-09.

## Context

SemuBot talks with children and adults at fairs, in schools, in the lab and in a children's
hospital. The speech loop
records audio from the microphone array, turns it into text, sends the text to a language model
and speaks the reply. The language model can run on the robot (`local` mode) or at a cloud
provider (`cloud` mode: Claude or OpenAI). Nobody had written down what the robot keeps, what
leaves it, and for how long. The thesis constraints: Estonian first, children as the main users,
no real children's audio in the thesis measurements before an ethics path exists, the robot must
work offline.

## What the loop does with speech today (facts from the code)

| Data | Where it goes | Kept where | Kept how long |
|---|---|---|---|
| Microphone audio | the brain node, 0.1 s chunks on the `audio` topic; voice activity detection on the robot | memory only, the current utterance (at most `UTTERANCE_LIMIT` seconds) | until the recogniser has answered |
| Audio of one utterance | the recogniser on the same computer (`127.0.0.1`: whisper-server or `asr_server`) | not written by either service | request only |
| Recognised text | the language model: on the robot in `local` mode; **Claude or OpenAI in `cloud` mode**, together with the system prompt and the last 12 exchanges | the brain's memory (history) | 12 exchanges, cleared after 5 minutes of silence or a mode or language change |
| Recognised text and the reply | the brain's log lines `[HEARD] ...` and `[SPEAKING] ...` | **the systemd journal on disk** | journald default: until the journal's size limit, weeks to months |
| Recognised text and the reply | the conversation log topic for the chest display (last 30 events) and the webapp through rosbridge | memory only, never written by the brain | 30 events; cleared from the chest display |
| Cloud usage | counts per day (requests, tokens, cost), no text | `~/.config/semubot/cloud_usage.json` | about a month |
| Recording events | `[REC]` log lines with loudness and timing, no audio and no text | journal | as above |
| API keys | `~/.config/semubot/brain.env` | the NUC's disk | until removed |

So: no audio is ever written to disk by the speech loop; the recognised text is written, twice,
by the journal; and in `cloud` mode the text of the conversation, children's words included,
leaves the robot to a provider abroad.

## Decisions

### P1. Audio stays on the robot and is never stored

Recognition runs on the robot's own computer. No component writes audio to disk, and none may be
added that does, except a test recording made on purpose with the consent of the person recorded
(the thesis measurements use FLEURS clips read by adults and synthetic clips, never a child).

### P2. Local mode is the default; cloud mode is a deliberate, visible exception

The robot starts in `manual` mode and the operator chooses. `cloud` mode may only be switched on
by the operator, is shown on the chest display, and is **off wherever the place says so** (the
children's hospital first): nothing a child says there goes to a cloud provider. At fairs, in
schools and in the lab, cloud mode is allowed for demonstrations with adults or with a parent
present who was told. Nothing but the system prompt,
the conversation text and the usage counts ever goes to the provider: no audio, no names the
operator knows, no location. The prompt tells the model not to ask for names, addresses, phone
numbers or health history.

### P3. The conversation text is not kept on disk

The `[HEARD]` and `[SPEAKING]` journal lines are the one place the robot keeps what people said.
Decision: these two lines are logged at **debug** level, off by default, so the journal holds the
recording events (times and loudness) and errors but not the words. The chest display's
conversation log stays in memory and is cleared on request; it is for the operator next to the
robot, not a record. The webapp reaches the same log through rosbridge, which has no login; the
robot's network must therefore be its own (hotspot or a lab network), never a public one.

### P4. What is kept, and for how long

| Kept | Why | How long |
|---|---|---|
| recording events (time, length, loudness, how it ended) | to tune the microphone and the detector | journal retention, capped at 1 month (`MaxRetentionSec=1month`) |
| errors from the services | to fix them | same |
| cloud usage counts, no text | cost control | 1 month |
| settings (voice, language, speed, threshold) | the operator's choices | until changed |

### P5. Settings per place

Where the robot is used decides a few settings, and they live in a place overlay
(`config/places/<place>.yaml` in `semubot_bringup`, chosen with `SEMUBOT_PLACE`, loaded after the
robot profile), not in the operator's head. The children's hospital is the first such place and
the strictest. For it, before the first visit: cloud mode disabled in the profile (not only
switched off; `SEMUBOT_PLACE=hospital` loads `config/places/hospital.yaml` from `semubot_bringup`
after the robot profile, and that file sets `cloud_enabled: false`), the conversation text
logging off, the robot on its own network, a written note for the staff in Estonian saying what
the robot keeps (nothing of what the child said; `docs/privaatsusteade.md`), and the ethics path
for any recording the thesis might want (none planned). Children's audio is used for measurements
only after that path exists, and then only with the host's and parents' consent. A fair or a
school needs no overlay today; the note and the own network apply everywhere.

## Consequences

- Two small code changes in `semubot_brain`: the two text log lines move to debug level; a
  profile key disables cloud mode where a place overlay says so. Done in semubot_brain PR #6.
- A place overlay in `semubot_bringup` that sets the key for the hospital, loaded by
  `deploy/start-brain.sh` after the profile when `SEMUBOT_PLACE` is set. Done in semubot_bringup
  PR #8 and here in 45523aa.
- One deploy change: `MaxRetentionSec` in the journal configuration of the robot computers. Done
  here in 1b9ff50.
- The webapp and chest display keep working; they never had a record.
- Nothing changes for the measurements already made: they use public and synthetic audio.

## Open

- Whether a host (the hospital first) wants the robot to keep nothing at all, even the recording
  events.
- Whether a cloud provider with a European data location would be acceptable for the fair
  setting; today the choice is between a US provider and local only.
