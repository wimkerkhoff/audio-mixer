# AudioMixer Roadmap

Open work only. `CLAUDE.md` says how things work *today* and records every removed feature and dead
end, so finished and dropped items are not kept here â€” the git history has them. Rough priority order
within each section.

Status: ðŸ› needs the room (a live session) Â· ðŸ”¬ needs a labelled capture first Â· ðŸ›  doable at a desk Â·
ðŸ’¡ idea

---

## Chosen next (operator, 2026-09-23)

1. **Calibrate the rig and record a labelled service** â€” the first four items of the next section,
   next time the rig is set up. Most ðŸ”¬ items wait on this recording.
2. **Crash-proof recordings** â€” the background writer per recorder (Recording and robustness).
3. **Code health** â€” split `MainViewModel` and add the listed tests (Code health).

2 and 3 are desk work and can go first; 1 needs the room.

## Next time the rig is set up

- ðŸ› **Calibrate the rig to âˆ’24 dBFS** (six transmitters and the lapel since 2026-10-04; on
  2026-10-24 the lapel's speech still read âˆ’31 dBFS). On 2026-09-23 the Rode strips read 13â€“17 dB
  under target after the gain moved from Windows to the receivers â€” unverified, because the
  calibration medians spanned several gain changes. Reset calibration, speak at each mic at working
  distance, adjust **transmitter gain or the Windows endpoint** (each receiver's output is already at
  its 0 dB maximum) until Diagnostics' `speech` goes green, reset after each change. Everything in
  finding 8 depends on it.
- ðŸ› **Read the room floor before anyone arrives** (a quiet minute, Diagnostics `floor`): it sets
  `SilenceFloorRms` and the leveler's idle hold (~6 dB above the bus floor).
- ðŸ› **Record a labelled fixture.** "Record all inputs" for a whole service while someone notes when
  the wrong mic was on and when it sounded bad; move it to `analysis\keep\` the same day. **No golden
  baselines exist in the repo** (`tools/baselines/` was never committed, and the original fixtures'
  WAVs were pruned) â€” record them from this capture with its own preset. Every ðŸ”¬ item below waits on
  it.
- ðŸ› **Use Lapel/Q&A/Singing as intended for a few services.** Each tap lands in the decisions CSV as a
  per-bus mode change, so the operators produce the singing/speaking labels the auto-detect needs.
- ðŸ› **The 30-second replug test**: note a receiver's container id, move it to another USB port, look
  again. The serial-derived identity is inferred, not observed, until this is done.
- ðŸ› **If the 19:38 capture failure recurs** (sustained crackle on both buses, cured by a restart):
  keep the log, note the time and what was being done (a replug?), and count holes per minute in the
  mix. The trigger is unknown.

## Automixer and levels

- ðŸ”¬ **Quick questions, and questions from the mic beside the presenter, still wait in Q&A.**
  Since 2026-10-25 a room mic breaks in over an active lapel at +14 dB over its learned pickup of
  the presenter (CLAUDE.md, Automixer): replayed, the A1 questions went from 1.7 s to 0.1â€“0.4 s.
  Left: (1) the room mic beside the presenter (B2 that day, which hears him at the lapel's own
  level) needs a questioner +14 dB over the lapel, so its questions waited as before (1â€“5 s);
  (2) 24 short stretches on B2 at +6.5 to +10 dB never got a mic in either version â€” quick
  questions or his voice, unlabelled; (3) a mic in constant RF dropout (C1, 22% of frames) learns
  slowly and gains nothing. Next: label the 2026-10-25 Q&A (10:25â€“10:31) so (2) can be judged;
  then consider a shorter pause break-in when far over the mic's learned figure, and whether the
  reclaim rule should use the learned figure too. Also: the scratch scripts that scored echo
  seconds, per-question delay and coverage from the decisions CSV are worth turning into a tool.

- ðŸ”¬ **Relative thresholds.** `PriorityActiveRms` (âˆ’40), `PriorityBreakInRms` (âˆ’45) and
  `SilenceFloorRms` (âˆ’55) are absolute and assume speech near âˆ’24; the rig's level has moved 20+ dB
  between sessions, and when it is off the mix chops (finding 8). Candidate: derive speech/silence
  from each channel's own settled calibration median. Needs a cold-start rule and a reset after gain
  changes.
- ðŸ› **Watch Lapel â†’ Q&A live.** The auto-switch (~2 s of room sound over âˆ’45 dBFS) is validated on two
  decision tracks and two replays only (CLAUDE.md, The UI). At the next services note when it fired
  and whether a real question started it; a false switch costs little (Q&A is still sensible), a
  missed one keeps a question off the stream. Also listen for how much of the first question is lost.
- ðŸ”¬ **Label the theology study** (`20260926-073500`, interactive). Its old-vs-new replays assume a
  room mic held â‰¥ 1.5 s is a talker; the one tenure the floor rule dropped (2:58, Rode B1, âˆ’45 to âˆ’56)
  is unverified, as is whether the lapel reclaim rule clipped any answer (the rule changed on
  2026-10-24; see the coupling item above). The labelling page built for
  the confession study (claude.ai artifact "Room Mic Takeovers") can be reused with new clips.
- ðŸ”¬ **In Q&A, a silent room still opens every mic.** After a room talker stops and before the
  presenter speaks, Gate's silent-room branch puts every routed mic at unity (the floor rule only
  covers the presenter's pauses). The Rode floors sit at âˆ’54 to âˆ’59 against `SilenceFloorRms` âˆ’55, so
  room tone and paper compete there. Candidate: hand the floor back to the lapel when the room goes
  quiet. Part of "Relative thresholds".
- ðŸ”¬ **Loud paper at a mic still breaks in, in Q&A.** âˆ’27 to âˆ’32 dBFS for seconds passes any level
  test (half the confession study's rustle survived the floor rule in replay). Lapel mode is the
  answer for teaching; in discussion it is unsolved, and pitch does not work (finding 9).
- ðŸ”¬ **Keep or remove flux-CV.** It no longer selects anything, and costs an FFT per voiced window per
  mic on the capture thread. Its remaining claim â€” that it rises on RF dropouts â€” was measured on the
  Anker links only. If a Rode session shows `fluxCv` tracking `drops=`, keep it as a diagnostic;
  otherwise remove it with its `/state` key, Diagnostics column and `naturalness.py`.
- ðŸ›  **The level alert should not trust a stale median.** On 2026-09-23 it said a live lapel was 17 dB
  low because the histogram still held pre-session silence. `calAgeMs` now exists; the rule could
  require a median younger than the last gain change or reset.
- ðŸ›  **Leveling by bus mode, with a limiter that never switches off.** Operator, 2026-12-20: one
  talker (Lapel) needs no leveling; Q&A is where quiet and distant questioners need lifting. Today
  leveler Off is a true bypass that takes the âˆ’1 dBFS limiter with it (`BusLeveler.Read`), so Off
  is unsafe with a hot input. Split the limiter out (always on), then choose leveling per mode:
  Lapel limiter only, Q&A Strong/Medium, Singing limiter only. Context: on 2026-12-20 the
  presenter's TX on receiver B peaked +4.6 dBFS (float, at +18.9 dB endpoint) and Strong sat at
  ~âˆ’10 dB the whole teaching; with it off it sounded louder and more natural. Lift stays capped
  at +12 and frozen under âˆ’45, so it cannot reach a talker at âˆ’50: placement still does that.
  Validate by replay on the theology (interactive) and confession (lapel) fixtures.
- ðŸ›  **A LUFS meter per bus.** Nothing measures loudness as broadcast does: the leveler, meters and
  calibration are RMS/peak dBFS. Add short-term and integrated LUFS (BS.1770) per bus to `/state`,
  the session record and the panel, so the leveler target and Strong vs Medium can be judged
  against what Zoom/OBS receive instead of by ear. Zoom runs with all its audio processing off
  (music-mode-like), so nothing after the mixer levels or limits: bus A's leveler and limiter are
  the stream's only loudness control. UI agreed 2026-12-20 (mock-up: claude.ai artifact "Stream
  loudness on the bus card"): bus A card only, one 3 s bar frozen in silence with a target band and
  the word Quiet/OK/Loud (amber off target); Checks after 5 min of speech > ~4 LU off, naming the
  mic that held the bus; numbers in Diagnostics/`/state`/session record. Set the band from a
  measured `mix-A`, not a guess.

## Operator safety and autopilot

- ðŸ›  **Soundcheck / preflight** (deferred by the operator 2026-09-21): a walked "speak into each mic"
  pass that checks level *and* which strip each transmitter landed on, plus both buses alive, bus
  mutes, Lapel/Q&A/Singing and no idle priority lapel. The only check that would have caught
  2026-09-20 before the meeting. Open question: warn-and-proceed or block.
- ðŸ›  **Test tone per bus.** One click plays a tone out bus A or B so the operator can see OBS/Zoom
  receive it before the service. On 2026-07-05 the first 10â€“15 min never reached OBS while bus A was
  live â€” the fault was downstream.
- ðŸ”¬ **Suggest Singing automatically.** Detect likely singing and *prompt* ("Switch to Singing?"),
  never switch. Untested candidate: room-to-room envelope correlation (a congregation in unison moves
  every mic together; one talker doesn't). The Anker-era test found nothing reliable; the DSP-free rig
  and the operators' toggle labels make it worth a second look. The 15-minute reminder already covers
  forgetting to switch back.
- ðŸ’¡ **Noise reduction by spectral subtraction, never a gate** â€” to lower HVAC during prayer. Cap the
  attenuation (6â€“12 dB) so it cannot mute anyone. Ship gate: offline on a labelled capture, `flux_cv`
  and `hf_burst` must not rise (musical noise).

## Recording and robustness

- ðŸ›  **A background writer per recorder.** Audio threads hand buffers to a queue; one thread per
  recorder writes them and rewrites the WAV header every ~10 s. Removes the only disk I/O from the
  audio threads and makes a crash or power cut lose seconds instead of the whole file. The naive
  version (flushing from the audio thread) caused 24 underruns/min â€” it is in `git stash`; verify the
  new one with the same flush-phase test.
- ðŸ›  **Log rotation / size cap.** Nothing rotates `%TEMP%\AudioMixer.log` (8.6 MB in one evening,
  ~285 MB over six days once). Rotate per launch, keep the last few â€” never delete without the
  retention rule being the operator's decision.
- ðŸ›  **RF drop edges into `/state` and the session record** (`InputSummary` has underruns and clipping
  but not `DropEdges`). On a non-gating mic, exact silence mid-speech can only be an RF drop or a
  transmitter switched off.
- ðŸ›  **Resync off the UI thread** (optional): it freezes the window ~1 s while every device restarts.
- ðŸ”¬ **The UI thread stalls mid-service, taking Checks and Lapelâ†’Q&A with it.** 2026-10-10: the
  1 s log lines and `decisions-*.csv` both stopped for **151 s** (06:41:31â€“06:44:02) plus several
  10â€“19 s holes, while audio ran on (bus A has no gap); outside those the 33 ms meter timer only
  managed a CSV row every ~141 ms instead of 100. `SwitchToQaOnRoomSpeech`, `RefreshHealth` and the
  decision track all ride that Background-priority `DispatcherTimer`. Cause unknown, no Windows hang
  event. A tick > 2 s late is now logged and written to the session's Actions ("window froze Ns
  from hh:mm:ss"); read those after the next service, then move the Q&A switch and decision track
  off the UI thread. 2026-10-24 (theology study): froze 10.0 s at 06:54:18 and 9.7 s at 07:14:00,
  plus 2â€“4 s three times at 06:34 while the operator re-routed bus B strip by strip.
- ðŸ› **Underruns are still counted after a receiver is unplugged** when the watchdog restart fails
  (`0x88890004`): 2026-10-24 06:33, B1/B2 logged 708 and 705 in one minute â€” the 2026-10-12 fix
  covers a capture the device ends, not this path. Inflates the session record's `Underruns`.
- ðŸ”¬ **Real underruns 06:35â€“07:15 on 2026-10-24**: 100â€“350/min summed over every routed mic, then
  near zero after 07:18. Count exact-zero holes per minute in `keep\mix-A-20261024-062726.wav` to see
  whether the stream crackled, and line it up with the UI freezes and CPU (OBS, Zoom).
- ðŸ› **Replay with a preset that has more strips than the fixture has mics crashes Diagnostics**
  (`MainViewModel.DeviceRows`, then `SessionRecorder.BuildSummary`, index past `_engine.Inputs`).
  Give replays a preset with the fixture's strip count until every `_engine.Inputs[i]` is bounds-checked.

## The rig

- ðŸ› **A third receiver (six transmitters).** Check with RÃ˜DE how many Wireless PRO systems coexist in
  one room first. Placement (see CLAUDE.md), battery logistics for 6 TX + 3 RX, and a labelled capture
  to decide where the transmitters actually go.
- ðŸ’¡ **Presenter on a Wireless PRO transmitter with a lav** instead of the wired Classic on the aux jack,
  if that separate gain path keeps being a nuisance â€” it would make every mic identical.
- ðŸ›  **Per-serial endpoint gain** (waits on the replug test): remember Windows gain per receiver serial
  and restore it on a new port. Opt-in and visible only â€” silently re-applying a boost over a
  corrected transmitter gain clipped the capture once.
- ðŸ›  **An identify flow**: tap a transmitter, the app shows which strip jumped. The recovery path when
  identity cannot be resolved (port-derived devices).

## Code health

- ðŸ›  **Split `MainViewModel`** (1,639 lines, twice the next file): device binding, recording, alerts,
  and a `PresetApplier` mirroring `PresetMapper` so the load/save round-trip is testable.
- ðŸ›  **Tests worth adding**: `DiagnosticRow.Build` state precedence, `OutputViewModel.RefreshVerdict`
  (the three causes of `winner = âˆ’1`), `DeviceList.Sync`, the stale-calibration health rule,
  `SessionRecorder`'s >5 s gap rule, and `RecordingRetention`'s oldest-first loop (needs an injectable
  free-space source).
- ðŸ›  **A synthetic replay source** â€” talker A/B/overlap/silence, a lapel bump over âˆ’40 dBFS â€” for
  situations no recording contains. Tiny and deterministic.
