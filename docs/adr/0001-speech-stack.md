# ADR 0001: the speech stack (ASR, LLM, TTS, language policy)

Status: **proposed** (2026-12-04). Every number is from a laptop (i7-13850HX, 8 threads for the
ASR and TTS runs, 28 for the LLM runs) and is marked "laptop"; the measurement on the NUC replaces
them before this record is accepted. Measurements and harness: Leonid Tšigrinski's thesis work,
November and December 2026.

## Context

The robot's brain (`semubot_brain`) runs one speech loop: voice activity detection, speech
recognition, a language model, text to speech. In November 2026 the loop worked but nobody had
measured it. The brain's README names the symptoms: about 50 s for the first reply after a mode
change, 5 to 15 s after that, and utterances cut at 15 s. The maintainer chose every component
by availability; the thesis measured the alternatives (thesis measurements) so that the choices become decisions with reasons.

Constraints: Estonian first, children as the main users, the robot must work without a network
(fairs, hospital), CPU-only host (the NUC), licences that allow a university robot image.

## Decisions

### D1. The system prompt is short and the history trim keeps the cached prefix

The 50 s first reply is the prompt, not the model: the brain's system prompt is 1 962 tokens and
a CPU prefills about 39 tokens per second (laptop). The trim rule that drops the oldest exchange
after the 12th throws the model's prompt cache away, so every later turn re-reads about 500 tokens
(15 s per turn, laptop). Decision: a system prompt of about 850 tokens, rated equal or better on the 31-question test set
(8.9 against 8.5 out of 10 for EstLLM), and a trim rule that cuts history in blocks so that the
prefix the model has cached stays identical between turns. Laptop effect: cold start 50 s to
19 s on EstLLM.

### D2. The language model stays TartuNLP Llama-3.1-EstLLM-8B-Instruct (Q4_K_M, llama.cpp)

Ten runs on 31 Estonian questions, five criteria, scored by Claude and checked by Leonid:
EstLLM with the short prompt 8.9, Gemma 3 12B 8.8, EstLLM plain 8.5, Gemma 4 E4B 7.5 (no
disqualifying answer but the weakest Estonian), Gemma 3 4B 7.5, EuroLLM 9B 7.1, Apertus 8B 6.3,
Qwen3 8B 6.0, Llama 3.2 3B 5.3. Gemma 3 12B matches EstLLM on behaviour and costs a 12 B
model's RAM and 1.5 times the time. Generation on a CPU is 6 to 9 tokens per second for every
8 to 9 B model at Q4; the model choice does not change the latency, the prompt does (D1).
Fallback if the Llama licence is a problem for the robot image: Apertus 8B (Apache 2.0), more
verbose. Thinking models (Qwen3, Gemma 4) must run with thinking off or they spend the answer
budget on hidden reasoning.

### D3. Speech recognition: TalTech streaming zipformer as the candidate, TalTech Whisper as the reference

Both are TalTech models trained on the same Estonian data. On 50 FLEURS Estonian clips (laptop,
8 threads, normalised word error rate, "no digits" = the 39 clips whose reference has no number):

| Model | WER all | WER no digits | Real-time factor |
|---|---|---|---|
| Whisper large-v3-turbo-et-2604, full context (the brain's model) | 12.6 % | 6.4 % | 1.31 |
| same, `-ac 768` (the brain's setting, cuts at 15 s) | 17.7 % | 11.5 % | 0.67 |
| streaming zipformer small, int8 | 15.2 % | 8.0 % | 0.07 |
| streaming zipformer large-w2n (numbers as digits) | 11.8 % | 8.3 % | 0.14 |
| NVIDIA Parakeet TDT 0.6B v3 (25 languages) | 18.3 % | 15.9 % | 0.06 |

Decision: the brain gets the streaming zipformer (sherpa-onnx, MIT, 70 MB int8) as its
recognition backend, Whisper stays available as the accuracy reference and for offline
transcription. Reasons: ten to twenty times less CPU time for one to two more errors per hundred
words; no 15 s window, so no truncation and no utterance limit in the VAD; a streaming model gives
partial text, so the language model can start before the person stops talking. Whisper's cost is
per 30 s window, not per second of speech: a 3 s utterance costs the same as a 30 s one (RTF 6 on
the short mixed clips), which is the wrong shape for a conversation. Parakeet is out: fastest and
twice the errors on Estonian. Not measured: the zipformer's partial-result latency in a real
stream; the NUC's fewer cores. Conditions for the integration (see "English input" below): gain
normalisation or automatic gain control in front of the zipformer, and the VAD's end-of-utterance
silence of at least 1.5 s before the last word is taken as final.

### D4. Text to speech: Pocket TTS primary, the TartuNLP voice kept and switchable

Three Estonian voices, ten sentences, blind listening by Leonid (2026-11-30): Pocket TTS
Estonian (reporter voice, CC-BY-SA, RTF 0.42 on a laptop CPU with the model loaded once) first,
Piper et_EE (MIT, RTF 0.03) second for sounding too young with wrong intonation, the current
TartuNLP FastPitch voice `mari` (CC-BY-NC-SA, RTF 3.1 over the public API, local speed unmeasured)
last for glitches. Pocket reads an English sentence understandably with an Estonian accent; the
TartuNLP service has no English voice. Decision (Leonid with the supervisors, 2026-12-02): Pocket
TTS is the primary voice; the TartuNLP voice stays installed and switchable at run time, as a
deliberate show of support for a University of Tartu result. The voice is a setting next to the
existing speaker and speed (`/semubot/tts_settings`), not a build-time choice. Follow-ups: a
consenting cloned voice for Pocket instead of the broadcaster sample; numbers written as words in
the prompt; the TartuNLP model files are gated on Hugging Face, so the robot image needs them from
an account with access.

### D5. Language policy: Estonian-only output by default, a bilingual mode as a setting

The robot answers in Estonian. An English reply is a rule breach in the rating rubric, because a
text-to-speech voice knows one language's letter-to-sound rules and the current voice reads
English as an Estonian speaker reading unknown words. With Pocket TTS an English reply is
understandable, so a second mode becomes possible: bilingual (Estonian and English), where the
model may answer in English and must return to Estonian when the person does. Very likely but not
final (Leonid, 2026-12-02): the Estonian-only mode speaks with the TartuNLP voice, the bilingual
mode with Pocket. The language mode and the voice are two settings, so this pairing is a default,
not a hard-wired rule. The bilingual mode needs its own prompt variant, rated before use, and a
measurement of English and mixed input on the recognition side (section "English input" below,
measured 2026-12-04). All ten language-model runs returned to Estonian after one English turn
(question q31), so the "return to Estonian" rule costs nothing on the model side.

## Consequences

- The brain's speech loop gets two backends it did not have (sherpa-onnx recognition, Pocket
  TTS) behind the same two HTTP shapes it uses today, so the ROS interface does not change for
  this ADR. The ROS 2 speech interface (topics, a dialogue action with streaming feedback,
  speech state for the face) is a separate ADR.
- Three settings become run-time settings: voice (TartuNLP or Pocket), language mode (Estonian
  or bilingual), and the existing speaker and speed. The `manual`/`local`/`cloud` modes stay what
  they are: where the language model runs.
- The 15 s utterance limit and the 30 s Whisper window disappear from the VAD with the zipformer.
- RAM on the host: EstLLM Q4 about 5 GB, zipformer 0.1 to 0.6 GB, Pocket TTS under 1 GB. Whisper
  (1.6 GB) is optional.
- Licences in the image: Llama 3.1 community licence (EstLLM), MIT (zipformer, Piper, whisper.cpp,
  sherpa-onnx), CC-BY-SA (Pocket Estonian), CC-BY-NC-SA (TartuNLP voice, non-commercial, fine for
  the university robot, to be checked if the robot is ever used commercially).

## Pending before this ADR is accepted

1. The NUC numbers: prompt size and prefill speed, a 15-turn conversation against the real
   llama-server, the FLEURS clips through both recognisers, Pocket TTS speed.
2. The zipformer in a live stream: partial-result latency and end-of-utterance behaviour.
3. The bilingual prompt variant, rated.
4. The cloned voice for Pocket.

## English input (measured 2026-12-04, laptop)

Same script, 50 FLEURS English clips (gain-normalised, the recordings are at 1 % of full scale) and
ten synthetic mixed sentences read by Pocket's Estonian voice. Normalised word error rate:

| Model | Estonian | native English | English words inside Estonian |
|---|---|---|---|
| Whisper turbo-et-2604 | 12.6 % | 11.2 % | 6.6 % |
| zipformer small | 15.0 % | 24.2 % | 13.2 % |
| zipformer large-w2n | 11.8 % | 25.7 % | 6.6 % |
| Parakeet TDT 0.6B v3 | 18.3 % | 5.0 % | 23.7 % |

So: the Estonian-only mode is unaffected (D3 stands). For the bilingual mode, English words inside
Estonian sentences work with the w2n zipformer as well as with Whisper; free native English needs
Whisper turbo-et (11 %), which TalTech trained with 500 h of English. A second English-only
recogniser is not worth its size. Two conditions found on the way, both for the integration: the
zipformer returns nothing on very quiet audio (26 of 50 English clips as recorded), so a gain
stage or automatic gain control goes in front of it; and a streaming model needs about 1.5 s of
trailing silence, or the end-of-utterance rule in the VAD, before its last word is final.
