# Music Trainer — Practice Loop Design (Plan 4A)

Date: 2026-12-22. Status: waiting for approval by the product owner.

This doc defines the first plan of the `App` layer. It adds to
`2026-11-19-music-trainer-design.md` (the "main spec") and to
`2026-12-22-motif-architecture-design.md` (the "architecture spec"). If
this doc conflicts with either one, this doc wins for Plan 4A.

## Intent and Why

Plans 1 to 3 built and tested four packages: `MusicCore`,
`PracticeModel`, `PracticeEngine`, and `PracticeStore`. No code connects
them to a mic, a speaker, or a screen. The main risk of the product is
still open: nobody knows whether live grading feels fast and correct on a
phone.

Plan 4A puts the practice loop on the phone. The product owner opens the
app, picks one of three sample routines, and practices it with a real
guitar. The app grades each attempt and saves the run.

## Decisions of the Product Owner

The product owner decided these on 2026-12-22.

- The `App` layer is split into one plan per part. The practice loop is
  the first plan.
- The circular routine view is not built for now. Every screen uses a
  basic list view with the most basic SwiftUI implementation. The main
  spec has this rule in the section "The Routine View Is a List for Now".
- The app has at least three sample routines. Every motif type is in at
  least one routine. A motif type is one of the nine presets of the
  architecture spec.

Every other rule in this doc is a call of the designer. Each one is open
to correction.

## Goals

- A user runs each sample routine from the first count-in to the summary
  screen on an iPhone.
- The click, the prompt sound, and the mic onsets share one time line, so
  that a timing grade measures the player and not the app.
- Each of the nine presets runs on the phone in at least one routine.
- Each run is saved to the history file. The routine list shows the
  streak of each routine.
- The logic that drives a run has unit tests that need no device, no mic,
  and no real time.

## Non-Goals

- No builder. The user cannot make or edit a routine or a motif.
- No saved routines. The three routines are fixed in code.
- No authoring: no record and edit, no notation entry, no TAB entry.
- No media import and no recorded snippets.
- No six-string calibration. The detector uses fixed values.
- No resume after the app is killed. Pause and resume inside the app
  work.
- No Bluetooth latency calibration.
- No trend charts and no history screen. The summary screen and the
  streak number are the only history views.
- No schedule editor. Every routine is due every day.
- No standard notation. A phrase shows as TAB text.
- No preview of the next target during the final bar.
- No automatic review and no manual replay of the last take.
- No audible backing for chords in a metered motif.
- No haptic click.
- No YouTube.

## Anti-Goals

- A timer on the main thread that decides when a click sounds or when a
  listening window opens.
- Grading logic in the app. Every verdict and every score comes from an
  evaluator of the motif.
- Custom drawing or custom layout.
- A code path that a sample routine needs but that a later built routine
  cannot use. The sample routines are data. The host reads only the
  attempt plan and the effective motif.

## Constraints

- No Swift compiler exists on the Windows machine. The Mac of the
  product owner is the only compiler.
- The product owner moves code to the Mac by copy and paste. The plan
  cannot add a binary file, for example an audio file or an image.
- The minimum system is iOS 17. The device is an iPhone.
- The constraints of both specs apply: local only, clean guitar signal,
  no stored audio of attempts.
- The mic rule of the architecture spec applies: the detector hears the
  mic only when no app audio reaches the speaker.

## Approaches

Three ways to drive the loop were considered.

1. **One audio engine and one time line.** The click, the synth, the
   clip, and the mic use one `AVAudioEngine`. Every event has a time on
   one time line in seconds. The app schedules each sound for an exact
   time, and each onset gets its capture time on the same time line. The
   timing error is about 1 ms plus the delay that iOS reports. This way
   needs the most code.
2. **Timers on the main thread.** A timer fires each click and opens each
   window. The mic reuses `AudioInput` of the probe app. This way needs
   the least code. A main-thread timer has a jitter of 10 to 30 ms. The
   pass window of the timing part is ±50 ms, so the jitter becomes a
   large part of every timing grade.
3. **A display refresh timer.** This way has the same jitter as way 2,
   in steps of the frame length.

**Decision: way 1.** The product owner approved it on 2026-12-22. The
logic that turns runner segments into timed steps goes in a package with
no audio import and no UI import, so unit tests cover it.

## What the User Sees

The app has four screens. Each one uses `NavigationStack`, `List`,
`Button`, and `Text`. The app runs in portrait.

```
Routines                       Time and technique
---------------------------    ---------------------------
Fretboard and ear       >      1  Rhythm      80 bpm   4 laps
  3 motifs   streak 2          2  Phrase      72 bpm   ramp
Time and technique      >      3  Technique   80 bpm   ramp
  3 motifs   streak 0
Song work               >      Routine laps: 1
  3 motifs   streak 5          [ Start ]

Practice                       Summary
---------------------------    ---------------------------
Phrase   2 of 3                Time and technique
Lap 1 of 1          [ o o o o ]  Score: 412
72 bpm                         Rhythm       180
e|----------------5--8-|       Phrase       232
B|----------5--8-------|       Technique    no points
G|----5--7-------------|       1 motif earns no points
                               Streak: 1
Last: pass  132 points
[ More ]  [ Pause ]            [ Done ]
```

- **Routine list.** One row per routine: the name, the number of motifs,
  and the streak.
- **Routine detail.** One row per slot: the motif name, the base value
  with its unit, and the end condition. A Start button starts the run.
  If a motif is not valid, the screen shows the reason and Start is
  disabled.
- **Practice screen.** The parts from top to bottom:
  - The routine lap, the motif name, and the position of the slot in
    the routine, for example "2 of 3".
  - The progress of the motif: "Lap n of m" for `LapCount`, or the
    elapsed time and the limit for `Duration`. "More" changes m or the
    limit at once.
  - The base value of the attempt, and the click indicator for a
    `Metered` motif.
  - The prompt. The section "Prompts" defines it for each target.
  - A countdown for a `Free` motif.
  - One line with the result of the last attempt.
  - The answer buttons of a tap quiz, or the two zones "good" and
    "again" of a self-graded motif.
  - The buttons "More" and "Pause".
- **Pause sheet.** The buttons "Resume" and "Quit".
- **Summary screen.** The run score, one line per slot, one line for the
  motifs that earn no points, and the streak.

### Prompts

| Target | Shown | Heard |
|---|---|---|
| Note | The note name. The register range, if `showRegister` is on. | Nothing. |
| Interval | The interval name and direction for "named". "Listen" for "blind". | The reference tone, if `referenceTone` is on. |
| Phrase | TAB in monospaced text for "shown" and "both". | The phrase, for "heard" and "both". |
| Chord | The chord symbol. A tap quiz shows "Listen" in its place. | The chord, if `audible` is on: block or arpeggio. |
| Clip | The clip name, the pass kind, and a progress bar. | The clip, in an audible pass. |

- TAB uses the position of each note. For a note with no position, the
  app uses the first entry of `Instrument.positions(for:)`.
- A rhythm motif is a phrase. It shows as TAB too.
- After a tap quiz attempt, the result line shows every accepted label.

## Structure

```
MusicCore, PracticeModel, PracticeEngine, PracticeStore, DetectorKit   exist
PracticeSession   new   -> PracticeModel, PracticeEngine, PracticeStore
DetectorAdapter   new   -> DetectorKit, PracticeModel
TrainerApp        new   -> all of the above   (target MusicTrainer)
App               exists, unchanged           (target MusicTrainerProbe)
```

### `PracticeSession` (new package)

It imports no audio framework and no UI framework. It has four parts.

- **`SessionDriver`.** It owns one `RoutineRunner` for one run. It turns
  each segment into timed steps, calls the outputs, collects the answer,
  and reports to the runner. It publishes one state value for the view.
- **Three protocols that the app implements.**
  - A time line: the current time in seconds, and "call me at time T".
    It also serves as the `RunClock` of the runner.
  - A sound output: "play these click cues from time T", "play this
    prompt sound at time T", "play this clip range at time T with this
    speed", and "stop all".
  - A note source: "give me the notes with an onset between time A and
    time B". This replaces the `start()` and `stop()` pair of
    `PitchDetecting`, because two attempts in a row share one boundary.
- **`RecordBuilder`.** It converts the events of the runner to a
  `RunRecord`. The rules are in the Plan 3 handoff, section "What Plan 4
  must know".
- **`SampleRoutines`.** The three routines and their motifs as data.

The test target has a manual time line, a recording sound output, and a
scripted note source.

### `DetectorAdapter` (new package)

It holds the only code that imports `DetectorKit`, apart from the two
app targets that feed it. It wraps one `DetectionEngine`. It receives
mic samples with their time, and it answers the window query of the note
source. One function maps a `DetectionEvent` to a `PlayedNote`:

| `PlayedNote` | Source |
|---|---|
| `pitch` | The single note of the displayed detection. A detection with more than one note is dropped. |
| `centsError` | `centsOffset` of the fast path, or 0 if it is nil. |
| `onsetMs` | The time of `onsetSample`, relative to time zero of the window. It can be negative. |
| `endMs` | The time of `endSample`, or nil. |

The window query returns every event that has a displayed detection at
the time of the query. An event that has not ended yet is included, with
an `endMs` of nil. A later correction of that event does not change a
result that the runner already has.

The architecture spec puts the adapter in `App`. A package gives the
mapping a unit test.

### `TrainerApp` (new folder, target `MusicTrainer`)

- One audio class that owns the `AVAudioEngine` and implements the time
  line and the sound output.
- The synth, the click sound, and the clip player.
- The audio route reader, which implements `AudioRoute`.
- A `MediaLibrary` that resolves the sample clip.
- One view model, which owns the store and starts a driver.
- The four screens.

### Changes to existing code

- **`PracticeEngine`, time base.** `AttemptPlan` gets a `timeBase`
  property. It is the time base of the motif with the value of the
  attempt applied. `Segment.countIn` and `Segment.rest` get a `timeBase`
  value too. For a rest, it is the time base of the attempt that comes
  next, and the runner computes the rest length from it. Today the
  runner uses the base tempo of the motif for a rest. This closes the
  parked decision "Time base for the host".
- **`PracticeEngine`, late self-grade.** The self-grade of the final
  attempt of a motif stays open after the runner leaves the slot. Today
  it closes when the next visit starts, so the tap of the user after the
  final attempt is lost. The new rule has two parts.
  - Inside a run, the open self-grade closes at the next
    `finishAttempt`, `pause`, or `quit`.
  - At the end of a run, `next()` returns `.finished` and leaves the
    self-grade open. `summary()` closes it. Today `next()` closes it.
  This closes the parked decision "'More' after the final attempt" for
  the self-grade. "More" needs no change.
- **`project.yml`.** A second target `MusicTrainer` with the bundle
  name `MusicTrainer`, portrait only, and the mic usage text. It gets
  its own scheme.
- **`App/AudioInput.swift`.** `TrainerApp` does not share it. The audio
  class of `TrainerApp` is new code, because it plays and records in one
  engine. The builder can copy from `AudioInput`.
- **`build.sh`.** It runs the tests of the two new packages and builds
  both targets. The new logs are `session-test.log`, `adapter-test.log`,
  and `trainer-build.log`.

## How a Run Works

### Before the run

1. The app builds each effective motif and calls `MotifValidator`. One
   issue blocks the run. The media capabilities come from the
   `MediaLibrary`. This closes the parked decision "Validation at run
   start".
2. If a motif uses the mic and the user did not grant mic permission,
   the app blocks the run and shows the reason.
3. The app builds one `HistoryItemStats` per motif from the stored runs.
4. The app makes the runner and calls `slotsNeedingHeadphones()`. If the
   list is not empty, the app asks once: connect headphones, or run
   those motifs with no grading.
5. The app starts the audio engine and the driver.

### The time line

- The time line is the host time of the audio system, in seconds.
- A sound that the app schedules for time T reaches the ear at T plus
  the output delay that iOS reports. The app schedules it that much
  earlier.
- A mic sample has a capture time. The app subtracts the input delay
  that iOS reports.
- With a Bluetooth route, the practice screen shows one warning line:
  timing grades are not reliable. The app applies no extra offset.
- The driver chains segments on the time line. The start time of a
  segment comes from the end time of the previous segment, never from
  "now".

### One attempt

1. **Prompt.** If `promptSeconds` is more than 0, the prompt sound plays
   for that time. The listening window opens when it ends.
2. **Window.** Time zero is the start of the window. The window lasts
   `listenSeconds`. For a `Metered` motif, the click cues of
   `Transport.attemptCues` run from time zero.
3. **Answer.**
   - **Mic.** The driver asks the note source for the notes from time
     zero minus `earlyListenMs` to the end of the window. If a prompt
     sound played and the route has no headphones, the driver drops each
     note with an onset before `guardMs`.
   - **Tap.** A tap on an answer button ends the window at once. The
     response time is the time from time zero to the tap. No tap before
     the end gives `Performance.none`.
   - **None.** The window runs to its end.
4. **Early end for a `Free` motif with the mic.** After each new note,
   the driver calls the evaluator of the motif with the notes so far. If
   the verdict is a pass, the window ends. With the `strict` option, the
   first note ends the window. This call decides the length of the
   window only. The runner still computes the stored result.
5. **Report.** The driver calls `finishAttempt` and shows the result of
   the attempt on the result line.

If `plan.micOpen` is false, the driver sends no notes.

### Between two attempts

The detector reports a note some time after its onset. The default
allowance is 150 ms, as a named parameter `gradeDelayMs`. So the result
of an attempt is not ready at the end of its window. Two cases exist.

- **The evaluator earns points** (`DetectorEvaluator`,
  `ChoiceEvaluator`). The driver waits `gradeDelayMs` after the window,
  then reports and calls `next()` at once. For a `Metered` motif, the
  gap is a whole number of bars at the tempo of the next attempt,
  counted from the end of the window. The driver uses the smallest
  number of bars that covers the rest length and the report. The click
  continues in the gap, with the cues of `Transport.attemptCues` for the
  gap length. The result: a rest of 1 bar costs no extra time, and a
  rest of 0 becomes a gap of 1 bar.
- **The evaluator earns no points** (`SelfEvaluator`, `ImprovEvaluator`,
  `NoEvaluator`). The driver reports 100 ms before the end of the
  window, as a named parameter `leadMs`. The next attempt starts exactly
  at the end of the window plus the rest length. A motif with a rest of 0 has no
  gap. In a rest, the click continues at the tempo of the next attempt. A note in the last
  250 ms of a window can be absent from the stored notes.

For a `Free` motif, the next attempt starts after the pause length of
the motif, and never before the report.

The default rest of a `Metered` motif is 1 bar for a pool with more than
one item, and 0 for a pool with one item. Chord changes and
improvisation must flow from one chord to the next, so their sample
motifs set `restBeats` to 0.

A count-in plays the cues of `Transport.countInCues`. A `Clip` count-in
is silent time with a countdown.

### Self-grade and "more"

- The two zones are active from the end of the first attempt of a
  self-graded motif. A tap grades the attempt that ended most recently.
- After the final attempt of the motif, the zones stay active until the
  next attempt of any motif ends. The runner change above makes this
  possible.
- After the final attempt of the run, the zones stay active for 3
  seconds, as a named parameter `finalGradeSeconds`. The driver then
  calls `summary()`. A run with no open self-grade has no such wait.
- A checked ramp with self-grade decides one attempt late, as the
  architecture spec says. The attempt after a "good" tap still runs at
  the old tempo. An attempt with no tap is not a try, so a user who
  never taps plays until the attempt limit of the lap.
- "More" adds to the motif that the runner is in. The runner leaves a
  motif at the `next()` that comes after its final attempt. That call
  comes 150 ms after the window for a motif that earns points, and
  100 ms before the end of the window for every other motif. So the user
  taps "More" before the final attempt ends. The progress line shows
  when the final attempt runs.

### Click

- The click indicator is a row of dots, one per beat. The current beat
  is filled. An accent cue has a larger dot.
- A count-in click is audible on every route. No window is open during a
  count-in.
- A click inside a window or a rest is audible only if the route has
  headphones and the `audibleClick` option of the motif is on.
- The app has no haptic click. A vibration of the phone can reach the
  mic and count as an onset.

### Pause, quit, and interruptions

- "Pause" stops all sound, calls `pause()`, and shows the pause sheet.
  "Resume" calls `resume()`. The attempt starts again after a count-in.
- The app treats each of these as a pause: the app goes to the
  background, a phone call or another interruption starts, or the
  headphones disconnect.
- "Quit" calls `quit()`. The app saves the run with the outcome `quit`.
- If the app is killed during a run, the run is not saved.

### After the run

1. The driver calls `next()` until it returns `.finished`, then calls
   `summary()`.
2. `RecordBuilder` makes the `RunRecord`. The day and the start date are
   the values from the start of the run.
3. The app calls `add` on the store and shows the summary screen.
4. If the write fails, the summary screen shows one line that says so.
5. If the run is not eligible for the streak, the summary screen shows
   one line with the reason. A run is eligible only if every attempt
   counts, as the main spec says. An attempt with the mic open counts
   only if the app detects an onset. A tap quiz attempt counts only if
   the user taps an answer.

### The history file

- The file is `history.json` in the Application Support folder of the
  app.
- If the store throws `unreadable` or `newerFormat` at launch, the app
  shows an alert with two choices. "Start a new history" renames the
  file to `history-damaged-<date>.json` and makes an empty store.
  "Continue with no history" runs the app with no store: no streak
  shows, and no run is saved. The app never erases the file.

## Sound

- **Synth.** One plucked-string synth makes every pitched sound: the
  reference tone, a chord as a block or an arpeggio, and a heard phrase.
  It writes samples to a buffer before the sound plays.
- **Click.** Two short tones: one for a normal cue and a higher one for
  an accent cue.
- **Clip.** The app plays a range of a local audio file. The speed comes
  from the value of the attempt. The pitch stays the same at every
  speed.
- **Sample clip.** At first launch, the app renders a short piece with
  the synth and writes it to a file in the Application Support folder.
  The `MediaRef` of the sample motif has a fixed ID, and the
  `MediaLibrary` resolves that ID to the file. The source declares all
  five media capabilities.
- **Audio session.** The app uses one session for play and record, with
  no voice processing, at 48 kHz. Without headphones, the output is the
  main speaker.
- **Mic rule.** The engine reads the mic for the whole run, and the
  detector receives every sample, because the detector keeps state
  between blocks. The rule is met in the driver: it sends no notes when
  `plan.micOpen` is false, and it drops the notes inside the guard time.

## The Sample Routines

Each routine and each motif has a fixed ID in code, so the history
stays with it between launches. Each routine has 1 routine lap and uses
`Instrument.guitar6`.

| Routine | Motif (preset) | Content | Parts that differ from the preset |
|---|---|---|---|
| Fretboard and ear | Note quiz | The 7 natural notes, any octave. `Free`, 5 s. | `WeightedSelector`. 8 laps. |
| | Interval quiz | Minor third, major third, fourth, fifth, ascending. Named, with reference tone. | 6 laps. |
| | Ear quiz | Major, minor, diminished, and augmented triads on all 12 roots. Block playback. | 8 laps. |
| Time and technique | Rhythm | A pattern of 1 bar on one pitch. 80 bpm. | 4 laps. |
| | Phrase | A lick of 8 notes in A minor pentatonic, 2 bars. | `ScheduledRamp` from 72 to 88 bpm in steps of 8. 1 lap. |
| | Technique drill | A chromatic pattern of 1 bar. | `CheckedRamp` from 80 to 96 bpm in steps of 8, 1 pass to advance, 3 tries per tempo. 1 lap. |
| Song work | Chord changes | Am, C, G, D. 2 bars per chord. 80 bpm. | `OrderedSelector`. `restBeats` 0. 8 laps. |
| | Improvisation | Am7, D7. 4 bars per chord. 90 bpm. | `OrderedSelector`. `restBeats` 0. 4 laps. |
| | Media loop | The sample clip, about 8 seconds. 2 audible passes, then 1 silent pass. | `Duration`, 60 seconds. |

The routines also cover the three time bases, the three progressions,
the two end conditions, the three selectors, and the five evaluators.

## Tests and Gates

- **`PracticeSession` tests.**
  - Each sample routine passes `MotifValidator`.
  - A scripted host runs each sample routine to `.finished` with the
    real runner and a manual time line.
  - The driver schedules each cue and each window at the expected time,
    for each of the two cases of "Between two attempts".
  - A tap, a self-grade, "more", a pause, a resume, and a quit each give
    the expected runner calls.
  - `RecordBuilder` gives the expected record for each event type.
- **`DetectorAdapter` tests.** The mapping, and the window query with
  notes before, inside, and after the window.
- **`PracticeEngine` tests.** The existing tests change for the new
  `timeBase` values. New tests cover the late self-grade.
- **`TrainerApp`.** It has no unit tests. The Mac build must compile
  both targets.

The plan has three gates. Gates 1 and 2 are two separate Mac builds, so
that an error in a package is found before the app code depends on it.
Work on `TrainerApp` can start before the result of gate 1 arrives.

1. **Package gate.** The product owner runs `./build.sh` on the Mac
   after the package tasks. Every package test passes.
2. **Build gate.** The product owner runs `./build.sh` again after the
   `TrainerApp` tasks. Both app targets compile.
3. **Phone gate.** The product owner runs each sample routine on an
   iPhone with a guitar and reports what feels wrong. The plan gives a
   checklist with one line per preset.

## Left to the Builder

- The names and the exact shapes of the driver state, the three
  protocols, and the view model.
- The synthesis method of the plucked string and of the click.
- The voicing of a chord for the synth.
- The notes of the rhythm pattern, the lick, the chromatic pattern, and
  the sample clip.
- The method that maps the output time and the mic capture time to one
  time line.
- The method that keeps the pitch of a clip at a lower speed.
- The parameters and the calibration values of the detector. The start
  point is the default `Parameters` and `Calibration.uncalibrated`.
- The split of the work into tasks and waves.

## Open Risks

- **A visual click is hard to follow.** A player hears a beat more
  exactly than a player sees one. If the phone gate shows that timing
  grades are poor with the visual click, the next step is the audible
  click with headphones as the recommended setup.
- **The detector with fixed calibration values.** The probe app used a
  calibration step. If the phone gate shows missed notes or false
  onsets, the six-string calibration moves up to the next plan.
- **Play and record in one session.** The probe app used a session for
  record only. The new session can change the mic signal or the delay.
  The phone gate is the first measurement.
- **A gap of 1 bar for detector motifs.** A static drill with detector
  grading does not loop with no gap. A loop with no gap needs a way to
  get the next plan before the current result is ready. That is a
  change to the runner, and it has no design.
- **"More" after the final attempt.** The user cannot add laps after
  the final attempt of a motif ends. A later change to the runner can
  permit it.

## Later Plans

The order is not decided.

- The builder: the routine list editor, the motif library, the generated
  forms, and saved routines.
- Authoring: record and edit, TAB entry, and notation.
- Media: file import, recorded snippets, and the YouTube slice.
- History: trend charts, the schedule editor, and erase commands.
- Calibration: the six strings, and the Bluetooth latency.
