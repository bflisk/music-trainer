# Music Trainer — Slice 1: Detection Probe

## Status

The product owner made these decisions on 2026-11-30 in a grilling
session. The questions came from the view of a session guitarist.

The design doc is `2026-11-19-music-trainer-design.md`. Slice 1 comes
before every feature in that doc.

## Intent and Why

The design doc says that the riskiest unknown is whether real-time
detection is fast and correct enough to build on. Slice 1 answers that
question with numbers. It has no motifs, no grading, no routines, and no
score.

Slice 1 is an app that listens to a guitar and shows what it hears: a
note, an interval, or a chord. It also shows how long each detection
took.

## Scope

- **In slice 1.**
  - A six-string calibration step.
  - A free mode: a black screen that shows what sounds now.
  - A test mode: a fixed, prompted test list with pass values.
  - A history bar with every detection and its times.
  - A CSV export of the history.
- **Not in slice 1.**
  - Motifs, routines, grading, scores, streaks, and the loop view.
  - Timing grades. Slice 1 does not compare onsets with a beat.
  - Any sound output.
  - A database. The history lives in memory only.
  - Alternate tunings. Slice 1 assumes standard tuning.

## Polyphony Is a Probe

- The design doc lists polyphonic support as a Non-Goal for the MVP. That
  decision stays.
- Slice 1 detects dyads and chords as a probe only. The polyphonic
  results inform later decisions. They cannot fail the slice.
- The polyphonic results decide whether the chord-change motif leaves the
  Open Questions of the design doc.

## Detectors

Two detectors run in parallel on the same mic signal. One detector cannot
serve both cases, because the polyphonic case needs a long window. E2 and
F2 are 5 Hz apart, and resolving them needs about 200 ms of signal.

- **Onset detector.** It finds the sample where the signal level rises
  sharply above the noise floor. Every detection time starts at an onset.
- **Fast detector (monophonic).** It reports one pitch as soon as the
  pitch is stable. The algorithm is a time-domain pitch tracker, for
  example YIN.
- **Slow detector (polyphonic).** It reports the set of notes that sound.
  The algorithm is a frequency-domain peak picker with a harmonic check.
  If it finds two or more notes, the screen changes from the note to the
  interval or the chord.
- The algorithms are simple on purpose. Slice 1 measures what simple
  algorithms reach before the project pays for better ones.

### Known weakness

The second harmonic of E2 is E3. The slow detector often cannot tell E2
alone from E2 plus E3. The naming rules accept this weakness (see Naming).

## Detection Times

The app shows two times for each detection. Both start at the onset
sample.

- **Algorithm time.** It ends at the last sample that the stable decision
  needed. This number shows whether the 40 ms settle time in the design
  doc is realistic.
- **Total time.** It ends when the label appears on the screen. It
  includes the input delay that iOS reports. This number shows how the
  app feels.
- **Stable** means that the same result appears on 3 frames in a row. A
  frame is one audio buffer. The count is a named parameter.
- **Correction.** If the label changes after the first stable output, the
  app records a correction. The correction rate is a key result of the
  probe.

## Events

The screen reports what sounds now. Onsets define the history entries.

- **Start.** An event starts at an onset. Onsets inside a group window of
  80 ms belong to one event, so one strum is one event. The detection
  time counts from the first onset of the group.
- **Ringing notes.** An onset after the group window starts a new event.
  The slow detector reports every note that sounds. If E2 rings under a
  new B2, the screen shows a fifth.
- **End.** The dash returns when the level falls to the noise floor plus
  a margin. The default margin is 6 dB.
- **History.** Each event creates one entry. A correction updates the
  entry and marks it.
- **Hold time.** Each entry stores how long the label held before the
  dash returned. This is a first measurement for the open question about
  note-end detection in the design doc.
- The group window and the margin are named parameters.

## Naming

Each detection shows two lines.

- **Line 1, the raw result.** Every detected note with its octave, from
  low to high. For example `E2 B2 E3 G#3 B3 E4`. This line is the truth
  of the probe.
- **Line 2, the name.** The app names by note name, not by the count of
  notes.
  - One note name, in any number of octaves: the note. For example `E`.
  - Two note names: the interval above the lowest note. For example
    `E + perfect fifth`. A power chord shows as `E5`.
  - Three or more note names: the best match from the chord table, with
    the lowest note as the bass. For example `E major` or `C major / G`.
  - If no table entry matches, line 2 shows `unknown`. Line 1 still shows
    the notes.
- **Chord table.** Major, minor, diminished, augmented, sus2, sus4,
  dominant 7, major 7, and minor 7.
- A missed octave changes line 1 but not line 2. The owner sees the error
  without a wrong name.

## Six-String Step

The app opens with this step. It serves the detectors, not a grade.

1. The app records 1 second of silence and stores the noise floor.
2. The app prompts each string, one at a time, from low E to high E.
3. The app advances when it hears a stable pitch.

- The step stores three things: the tuning offset in cents against
  standard tuning, the noise floor, and the level of each string. The
  detectors use all three.
- The step never blocks. If a string is far out of tune, the app shows
  the offset and continues.
- The six results are the first six entries in the history bar.
- A "skip" button reuses the last stored calibration.
- The user does not strum. A strum cannot calibrate anything.

## Modes

### Free mode

- The screen shows a dash while no note sounds.
- The screen shows a note, an interval, or a chord while notes sound.
- Nothing in free mode needs a tap while the user plays.

### Test mode

The app prompts each item and knows the expected result.

- **Single notes, dyads, and chords.** The app shows one item and waits
  for an event. It compares the result, stores correct or wrong, and
  shows the next item. No tempo applies.
- **Speed test.** The app shows the scale and the tempo, and gives a
  visual count-in. The user plays the full run. The app then compares the
  sequence of detected notes with the expected sequence.
  - The comparison is by order, not by time.
  - The result is the number of expected notes in the correct order, plus
    the number of extra notes and missing notes.
- **Chords count twice.** An entry stores whether line 2 is correct and
  whether line 1 is correct.
- **Repeat button.** The user can redo an item after a fumble. The app
  stores the redo count, so a fumble does not count as a detector error.
- **Summary screen.** At the end, the app shows the pass values next to
  the measured values, for each string and each test.

## Test List

The owner plays the list on three signals: an unplugged electric guitar,
an acoustic guitar, and a clean amp. The phone is in one stated position
for every run, for example 30 cm in front of the strings.

### Monophonic path

- **Test 1, every string.** Frets 0, 5, and 12 on each string, three
  times each. That is 54 notes.

  | String | Fret 0 | Fret 5 | Fret 12 |
  |---|---|---|---|
  | Low E | E2 | A2 | E3 |
  | A | A2 | D3 | A3 |
  | D | D3 | G3 | D4 |
  | G | G3 | C4 | G4 |
  | B | B3 | E4 | B4 |
  | High E | E4 | A4 | E5 |

- **Test 2, speed.** A one-octave scale in sixteenth notes, up and down,
  at 120, 150, and 180 bpm. The user plays one low run and one high run.
  - Builder's call: the low run is G major from G2 to G3 in second
    position.
  - Builder's call: the high run is G major from G4 to G5 at fret 12.

### Polyphonic path

- **Test 3, dyads.** Thirds, fifths, and octaves at three places on the
  neck.
- **Test 4, chords.** The open chords E, A, D, G, C, Am, Em, and Dm, and
  two barre chords. Builder's call: the barre chords are F major at fret
  1 and B minor at fret 2.

## Pass Values

### Monophonic path (decides whether the MVP design holds)

- At least 95% of the notes show the correct name.
- The correction rate is less than 5%.
- The algorithm time is at most 40 ms for 95% of the notes.
- If the path fails on the low strings only, the design doc changes its
  requirement. For example, the settle time rises to 60 ms for notes
  lower than A2.

### Polyphonic path (informs only)

The app records three numbers. None of them can fail the slice.

- The percentage of correct names on line 2.
- The percentage of correct raw note sets on line 1.
- The total time.

## Audio Input

- **Session mode.** `measurement`, with the record category. This mode
  turns off the system gain control and the speech processing.
- **Sample rate.** 48 kHz. If the device gives another rate, the app uses
  that rate and shows it.
- **Buffer size.** The app requests 256 frames, which is 5.3 ms at
  48 kHz. iOS can give a different size. The app reads the real size and
  shows it.
- **Input device.** The app uses the system input. It has no device
  picker. It shows the name of the active input.
- **Analysis windows.**
  - Fast detector: 2048 samples for notes lower than A2, and 1024 samples
    for higher notes.
  - Slow detector: 8192 samples, which is 171 ms.
  - Both detectors advance by one buffer.
- Every size is a named parameter.
- A window of 2048 samples is 43 ms. The low strings cannot meet the
  40 ms pass value with this window. The tests show whether a shorter
  window stays accurate on E2.

## Screen

- **Orientation.** Landscape only.
- **Main area, left 70%.** Black background.
  - Center, large: line 2, the name. A dash shows while no note sounds.
  - Under it, smaller: line 1, the raw notes.
  - Under that, small: the algorithm time and the total time in ms, plus
    the cents offset for a single note.
- **History bar, right 30%.** A scrolling list with the newest entry at
  the top. Each entry shows the kind (note, interval, or chord), the
  name, the raw notes, and both times. A corrected entry has a mark.
- **Debug line, bottom edge.** The sample rate, the buffer size, the
  input delay, and the input name.
- **Top edge, small buttons.** The mode switch, "recalibrate", "clear
  history", and "export CSV".
- **Test mode.** The expected item appears above the center label. The
  entry in the history bar turns green for correct and red for wrong.
- **Text size.** The center label is readable from 1 m.
- The screen stays awake while the app is open.

## History and Export

- The app keeps the last 500 entries in memory. The limit is a named
  parameter.
- The app erases the history when it closes. The user must export first
  to keep it.
- **Each entry stores:** the mode, the kind, line 1, line 2, the cents
  offset, the algorithm time, the total time, the hold time, the
  correction mark, and the onset time.
- **A test entry also stores:** the test number, the expected value,
  correct or wrong for each line, and the redo count.
- **The CSV header stores:** the sample rate, the buffer size, the input
  delay, the input name, and the calibration values.
- One CSV file holds the entries of both modes.

## Build Workflow

The owner writes no code on the Mac. All code is written on a Windows
machine that has no Swift toolchain. No compiler checks the code before
it reaches the Mac. The owner accepts this limit.

- **Platform.** Native iOS, Swift and SwiftUI. Builder's call: the
  minimum version is iOS 17, and the app supports iPhone only.
- **Two parts, one repo.**
  - A detector package with no Apple imports. It holds the onset
    detector, both pitch detectors, the naming rules, and the event
    logic. It takes audio buffers and returns events.
  - A thin app shell. It holds the mic input, the six-string step, the
    screen, the history bar, and the export. It holds no logic that a
    unit test must cover.
- **Unit tests.** The detector package has unit tests with synthetic
  plucked-string signals. The tests run on the Mac only.
- **Project file.** An XcodeGen `project.yml` file describes the Xcode
  project. The Mac generates the project. Nobody edits a project file by
  hand.
- **Transfer.** Git moves the code. The owner pulls on the Mac.
- **Return path.** A `build.sh` script on the Mac runs XcodeGen,
  `xcodebuild`, and the unit tests. It writes the full output to a
  `build-logs/` folder. The owner commits and pushes the logs. The
  builder reads the logs on Windows and corrects the code.
- **Debug recording.** The app shell has a debug switch that saves the
  raw mic buffers as a WAV file. The unit tests can then use real guitar
  recordings.
- **Mac requirements.** Xcode and XcodeGen.
- The owner does the tests with the guitar on the iPhone by hand.

## Named Parameters

| Parameter | Default |
|---|---|
| Stable frame count | 3 |
| Onset group window | 80 ms |
| Dash margin over the noise floor | 6 dB |
| Silence time for the noise floor | 1 s |
| Requested buffer size | 256 frames |
| Fast window, notes lower than A2 | 2048 samples |
| Fast window, other notes | 1024 samples |
| Slow window | 8192 samples |
| History limit | 500 entries |

## Left to the Builder

- The exact onset detection method and its threshold rule.
- How the fast detector picks its window before it knows the pitch.
- The harmonic check of the slow detector.
- The exact dyads and neck positions of test 3.
- The CSV column order.

## Deferred

The owner deferred every question that does not concern slice 1. A new
grilling session covers these branches of the design doc after the first
CSV export from the iPhone exists.

- The visual or haptic cue as the default for timing.
- The pass rule against the note/interval motif.
- The tracker limits on the low E string.
- The length of the default ramp.
- The six-string calibration before every run.
- The open questions that the design doc lists.
