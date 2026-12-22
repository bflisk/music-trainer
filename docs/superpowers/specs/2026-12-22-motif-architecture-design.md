# Music Trainer — Motif Architecture Design

Date: 2026-12-22. Status: first pass, waiting for approval by the product
owner.

This doc defines the object model of the app. It adds to
`2026-11-19-music-trainer-design.md` (the "main spec"). If this doc
conflicts with the main spec, this doc wins. The section "Changes to the
Main Spec" lists each conflict.

## Intent and Why

The main spec assumes that every motif has a tempo, listens through the
mic, and is graded by the detector. The product owner accepted new
requirements on 2026-12-22 that break this assumption: media loops,
self-graded drills, ear quizzes with a tap answer, time-boxed motifs, and
listen back. The product owner also wrote that the app must not depend
too strongly on the note detection algorithm.

The app needs one object model in which a new kind of practice is an
addition and not a rewrite.

## Goals

- One `Motif` class covers every kind of practice in the accepted
  requirements.
- A new prompt, answer method, grader, tempo rule, or end rule is one new
  class. No existing class changes.
- Detection is one grader among several. Only one adapter imports
  `DetectorKit`.
- The model and the run logic run in unit tests with no device, no mic,
  and no real time.
- A routine definition stays serializable to a seed.

## Non-Goals

- No detector grading of chords in the MVP, and no chord entry through
  the mic.
- No combined end conditions in the MVP.
- No spaced repetition with due dates.
- No instruments without strings and frets.
- No quiz that asks for the inversion of a chord.
- No implementation plan. This doc defines structure and rules only.

## Anti-Goals

- A motif type that exists as a subclass with its own copy of grading or
  timing code.
- A view that decides which setting is advanced, or which combination of
  parts is valid.
- A routine definition that changes while a run is in progress.
- Points for something that the app did not measure.

## Constraints

- The constraints of the main spec apply: iOS only, local only, clean
  guitar signal, no stored audio of attempts, no position check.
- YouTube content plays only through the embedded player, with the video
  visible. The app never gets the audio samples. The builder must check
  the exact player limits against the current YouTube documentation
  before the implementation plan.
- The mic opens only when no app audio reaches the speaker.

## Approaches Considered

1. **One class per motif type (inheritance).** `PhraseMotif`,
   `MediaLoopMotif`, and others inherit from `Motif`. It is quick to
   read. The requirements vary on several independent axes, so each new
   combination needs a new subclass, and grading code is copied between
   subclasses.
2. **One `Motif` class made of interchangeable parts (composition).**
   Each axis is a protocol, and a motif holds one implementation of each.
   A new feature is one new implementation. The cost is more small types
   and a validation step for combinations that make no sense.
3. **One config struct with enum switches.** All behavior sits in large
   `switch` statements. Each new case touches every switch.

**Decision: approach 2.** The product owner chose it on 2026-12-22. The
motif types in the UI become named presets of parts.

## The Object Model

```
DEFINITION (immutable data, this is the seed)
  Routine ── Instrument
     └── [Slot] ── motif ID, optional overrides
  MotifLibrary ── [Motif]
     Motif ── TimeBase
          ├── Prompt, Response, Evaluator, Progression, EndCondition
          └── Pool ── [Target]   + Selector

RUNTIME (state for one run, never in the seed)
  RoutineRunner ── current slot, lap, tempo, pause state, extensions
     ├── Clock, Transport (metronome, count-in, media playback)
     └── interfaces: PitchDetecting, MediaLibrary, ItemStats, AudioRoute

RECORDS (player data)
  RunRecord ── [AttemptRecord] ── AttemptResult
  Streak, Trend
```

### The five parts

Each part is a protocol. A motif holds exactly one of each.

| Part | Question that it answers | Implementations in the MVP |
|---|---|---|
| `Prompt` | What does the app present? | Note name, interval, notation or TAB, chord, media clip |
| `Response` | How does the user answer? | `MicResponse`, `TapResponse`, `NoResponse` |
| `Evaluator` | Who judges the answer? | `DetectorEvaluator`, `ChoiceEvaluator`, `SelfEvaluator`, `ImprovEvaluator`, `NoEvaluator` |
| `Progression` | How does the tempo change, and when is a lap complete? | `FixedTempo`, `ScheduledRamp`, `CheckedRamp` |
| `EndCondition` | When does the motif end? | `LapCount`, `Duration` |

- `NoEvaluator` is a Null Object. A motif always has an evaluator, so no
  consumer checks for `nil`.
- A `Response` produces a `Performance`: `notes`, `choice`, or `none`.
- An `Evaluator` returns an `AttemptResult`: an optional verdict (pass or
  fail), an optional score, and a list of measurements.
- `ScheduledRamp` and `CheckedRamp` can share a `Ramp` base class.

### Time base

A motif has one of three time bases.

- **`Metered`.** A tempo and a time signature. The main spec rules apply.
- **`Clip`.** A duration and a playback speed. A ramp changes the speed.
  The count-in is a number of seconds. A clip can carry an optional BPM
  and a beat offset, and it then gets a click. This option needs a media
  source with beat sync.
- **`Free`.** No beat. The app waits for the answer until a timeout.
  - The user sets the timeout per motif in basic mode. The default is 5
    seconds. The practice screen shows a countdown.
  - The pause between prompts is an advanced setting. The default is 0.5
    seconds.
  - The first correct note before the timeout decides the attempt. Wrong
    notes before it are recorded. The response time shows the search.
  - A per-motif "strict" setting, in advanced mode, makes the first note
    decide.

### Attempts, laps, and the end of a motif

- One **attempt** is one presentation of one target: one prompted note,
  one play of a phrase, one pass of a clip, or one chord. Designer's
  call.
- For a clip, an audible pass is one attempt and a silent pass is one
  attempt. The `AttemptRecord` stores which kind it was. The pattern of
  audible and silent passes continues across laps.
- `Progression` reports when a **lap** is complete. `EndCondition`
  reports when the **motif** is complete.
- For `FixedTempo`, one lap is one attempt. This is the motif lap count
  of the main spec.
- For a ramp, one lap is one pass through the ramp.
- With `Duration`, the attempt in progress finishes before the motif
  ends. A ramp that reaches its end tempo holds that tempo until the
  timer ends.
- A motif holds one `EndCondition` in the MVP. A later `AnyOf` composite
  conforms to `EndCondition`, so `Motif` needs no change for it.

### Checked ramp

- `CheckedRamp` has an `onFail` policy: `stepDown` (default) or `stop`.
  Advanced mode shows the policy.
- `stepDown`: after the tries at one tempo are used with no pass, the
  tempo decreases by one step. The ramp never goes below its start tempo.
- `stop`: the main spec behavior. The lap ends.
- A lap succeeds when the user passes the end tempo.
- A lap has an attempt limit: the number of tempos, counting the start
  tempo, times the tries per tempo. Advanced mode can replace it with a
  fixed number. With `Duration`, the timer is the limit.
- The headline result is the highest clean tempo. A later step down does
  not reduce it.
- The builder shows the shortest and the longest duration of a ramp.
- A checked ramp needs a verdict. `DetectorEvaluator`, `ChoiceEvaluator`,
  and `SelfEvaluator` give one.

### Self-grading

- The loop does not stop for a grade. The screen has two large zones:
  "good" and "again".
- A tap grades the attempt that ended most recently.
- An attempt with no tap has no verdict. A checked ramp ignores it for
  the tempo decision: it is not a pass, not a failure, and not a try at
  that tempo.
- An attempt with no verdict still counts toward the attempt limit of
  the lap, so a lap always ends. Designer's call.
- The ramp decision for an attempt happens one attempt later.
- After the final attempt of a lap or a motif, the grade zones stay
  active during the rest beats or the count-in that comes next. If no
  tap arrives, the attempt has no verdict. Designer's call.

### Tap quiz and catalogs

- A `Catalog` is a list of data rows. The app ships catalogs for chord
  qualities, intervals, and scales. A `ChordQuality` has a name, a list
  of intervals in semitones, and a family.
- The user ticks families or single rows. The ticked rows become the
  pool. The user can add custom chord qualities.
- A target is a quality plus the free dimensions: the root and the
  inversion. A `Target` has an `answerLabel`. The buttons show the
  distinct labels of the pool.
- The root comes from the transposition set of the main spec. The
  default is all 12 roots in random order.
- Inversions are a tick box per motif.
- Playback is a basic setting: block (default) or arpeggio.
- A tap quiz needs a pool with 2 or more labels. The maximum is 8
  buttons. With more labels, the screen shows the target and 7 random
  labels. The button order is fixed during a motif.
- `ChoiceEvaluator` compares interval lists, not names. If the sounding
  notes match more than one ticked quality in any inversion, each match
  passes. The feedback shows all valid names. The history counts the
  attempt under the intended quality.

### Chords that the user plays

- `DetectorEvaluator` is strictly monophonic. The validator refuses it
  for a chord target.
- A chord is a valid prompt and target in the MVP. The user enters it by
  name from the catalog, or in TAB.
- A played chord is judged by `SelfEvaluator` or `NoEvaluator`.
- Improvisation over chords uses `ImprovEvaluator`. An arpeggio is a
  phrase target and uses `DetectorEvaluator`.
- With a random selector, the next chord shows during the final bar of
  the current chord.
- Two chord mechanisms exist, and they share one `Chord` type.
  Designer's call.
  - **A chord as a pool target.** One chord is one attempt. The motif
    sets the bars per chord. The default is 2 bars. The selector picks
    the chords randomly or in order. This serves the chord set of the
    behavior document.
  - **The harmonic context of the main spec.** A progression with a
    length in beats per chord sits inside one motif, behind targets of
    another kind. One pass through the progression is one attempt. This
    serves a phrase or an arpeggio that follows the chord changes.
  - `ImprovEvaluator` reads "the current chord" from the mechanism that
    the motif uses.
- A later `ChordEvaluator` is one new class. Its release depends on the
  result of the Slice 1 probe.

### Selectors

- `RandomSelector` and `OrderedSelector` come from the main spec.
- `WeightedSelector` picks weak items more often.
  - The weight of an item comes from the verdicts of its last 20
    attempts, across runs, on the current content version.
  - The weakest item is at most 3 times as likely as the strongest.
  - An item with no history gets the highest weight.
  - The rule "exclude the previous pick" applies.
  - The selector reads history through `ItemStats`, a read-only
    interface. The runner loads the statistics when the motif starts and
    updates them in memory during the run.

### Media

- A `ClipTarget` holds a `MediaRef` and two loop points. It never holds
  audio.
- `MediaLibrary.resolve` turns a `MediaRef` into a `MediaSource`, or
  returns nothing. "Missing media" is one code path for a seed
  placeholder, an erased file, a removed video, and no network.
- If the media of a motif is missing during a run, the runner skips the
  motif and marks it in the history. The run still counts for the
  streak.
- Each `MediaSource` declares its capabilities. The builder hides each
  setting that the source does not support.

| Capability | Local audio, recorded take | YouTube |
|---|---|---|
| Speed in 5% steps from 50% to 100%, pitch kept | Yes | No. The fixed steps of the player. |
| Exact loop | Yes | No. A seek with a short gap. |
| Beat sync for a click | Yes | No |
| Silent pass | Yes | Yes, muted video |
| Offline | Yes | No |

- A clip prompt has two settings: audible passes and silent passes. The
  motif alternates between them.

### Mic rule and listen back

- The mic opens only when no app audio reaches the speaker. With
  headphones, the mic can open during any pass. With the speaker, the
  mic can open during a silent pass only.
- When a run starts and a motif needs the mic during audible output, and
  no headphones are connected, the app asks once: connect headphones, or
  run the affected motifs with no recording and no grading. Affected
  attempts have no verdict and are marked in the history.
- If the headphones disconnect during a run, the app treats it as a
  pause.
- `MicResponse` keeps the last take in memory. The next attempt erases
  it. The app stores no audio of an attempt.
- A snippet that the user records on purpose as a loop source is
  different. The app stores it as a file, like an imported audio file,
  and `MediaLibrary` resolves it. The rule "no stored audio" of the main
  spec covers attempts only. Designer's reading of the behavior
  document.
- Manual replay is a runner command during a pause or between motifs.
  The run clock stops while it plays.
- Automatic review is a per-motif setting, off by default. The app plays
  the take, with the original clip or phrase if one exists, after each
  attempt.

### Library, slots, and versions

- Motifs live in a library. A routine holds an ordered list of slots.
- A slot holds a motif ID and optional overrides of `EndCondition` and
  `Progression`. A slot with no override uses the defaults of the motif.
- A slot can change the tempo of a `Metered` motif, the speed of a
  `Clip` motif, and the timeout of a `Free` motif. A slot cannot change
  the kind of time base.
- A motif has one history across all routines. A "duplicate" command
  makes an independent motif.
- The app warns before an edit to motif content that affects more than
  one routine.
- A motif has a content version. The version increases when an edit
  changes what the user plays or who judges it:

| Edit | New version |
|---|---|
| A target changes | Yes |
| The pool gains or loses an item | Yes |
| The kind of evaluator changes | Yes |
| A score parameter or threshold changes | No |
| The name or a default changes | No |
| A slot override changes | No |

- Each `AttemptRecord` stores the content version. A trend chart marks
  each version change. Headline results use the current version. A
  toggle shows all versions.

### Extra iterations

- The practice screen has one "more" button while a motif is active or
  in its rest beats. One tap adds the amount at once.
- The amount is an app setting: laps for `LapCount`, minutes for
  `Duration`. The defaults are 2 laps and 1 minute.
- The runner holds the extension as run state. The definition does not
  change.
- Each extra attempt has an `isExtra` flag. It feeds the history and the
  trends. The run score excludes it.

### Scoring

The app awards points only for what the app measured.

| Evaluator | Points | History shows |
|---|---|---|
| `DetectorEvaluator` | Yes, the main spec score parts | Score, metrics |
| `ChoiceEvaluator` | Yes: pitch part for a correct answer, speed part for the response time | Score, accuracy per label |
| `SelfEvaluator` | No | Pass rate, highest clean tempo |
| `ImprovEvaluator` | No | The main spec metrics |
| `NoEvaluator` | No | Attempt count, time |

The run summary shows the points, and one line for the motifs that earn
none.

The product owner decided on 2026-12-22 that the first build of
`DetectorEvaluator` computes three score parts: pitch, timing, and
speed. They need only what `DetectorKit` returns today: an onset, a
note, one mean cents value, and an end point. The duration part, the
dynamics part, and the pitch contour stay in the model with 0 points.
They get code after `DetectorKit` can measure level and contour.

### When an attempt counts for the streak

The main spec says that an attempt counts if the app detects one onset.
That rule needs the mic. The rule for all cases is this. Designer's
call.

- With the mic open: the app detects at least one onset.
- With `TapResponse`: the user taps an answer. A timeout does not count.
- With `NoResponse`, or with the mic closed by the mic rule: the attempt
  runs to its end with no pause.

### Presets

A preset is a named set of parts. It is the entry point in the builder.
The list is the designer's call.

| Preset | Time base | Prompt | Response | Evaluator |
|---|---|---|---|---|
| Note quiz | `Free` or `Metered` | Note name | Mic | Detector |
| Interval quiz | `Free` or `Metered` | Interval, named or blind | Mic | Detector |
| Phrase | `Metered` | Notation or TAB, shown or heard | Mic | Detector |
| Rhythm | `Metered` | Rhythm pattern | Mic | Detector |
| Technique drill | `Metered` | Notation or TAB | Mic | Self |
| Chord changes | `Metered` | Chord | Mic or none | Self or none |
| Improvisation | `Metered` | Chord | Mic | Improv |
| Ear quiz | `Free` | Chord, interval, or scale, heard | Tap | Choice |
| Media loop | `Clip` | Media clip | None or mic | None or self |

Each preset accepts each `Progression` and `EndCondition` that the
validator permits.

### Settings and advanced mode

Each part describes its settings as data. The builder generates its
form from the descriptors.

```swift
struct Constraint {
    let range: ClosedRange<Double>?
    let step: Double?
    let choices: [Value]?
}

struct SettingDescriptor {
    let key: String
    let defaultValue: Value
    let basic: Constraint?       // nil = hidden in basic mode
    let advanced: Constraint
}
```

- A motif stores one value per setting. The mode changes the editing
  control, not the stored value.
- The basic constraint is a subset of the advanced constraint. The
  default value satisfies the basic constraint. A unit test checks both
  for every descriptor.
- A value that the current mode does not allow stays active and shows as
  read-only. This is also the rule for a seed that a basic mode user
  receives.

### Validation

Each part declares the capabilities that it requires and provides. One
`MotifValidator` compares them. It checks the effective motif, which is
the motif with the slot override applied.

| Rule | Reason |
|---|---|
| `CheckedRamp` requires a verdict | The ramp advances on a pass |
| `DetectorEvaluator` requires `notes` and single-note targets | The detector is monophonic and needs mic audio |
| `ChoiceEvaluator` requires `choice` and 2 or more labels | A quiz needs a wrong answer |
| A BPM ramp requires a `Metered` time base | A clip has a speed, not a BPM |
| A click on a clip requires beat sync | The app must align to the audio |
| The speed score part requires a prompt that ends before the answer | Response time needs a start point |

The validator runs in three places:

1. The builder, which offers only valid choices.
2. Seed import.
3. The start of a run, for the rules that depend on the audio route.

### Instrument

- `Instrument` is a value object: the number of strings, the open-string
  pitches, the number of frets, and the range. The routine tuning of the
  main spec is a property of it.
- Calibration, TAB, the position heuristic, chord voicings, and the
  validator read it.
- The MVP ships the six-string guitar. The routine holds the instrument.

### Seed

The seed rules of the main spec apply, with these additions.

- The seed contains the full motifs of the routine, not library IDs. On
  import, each motif enters the library as a new motif at version 1 with
  a clean history.
- The seed carries the instrument, the slot overrides, and each custom
  catalog row that the routine uses.
- A YouTube clip travels as the video ID, the loop points, and the
  speed.
- A local audio file or a recorded take travels as a placeholder: the
  name, the length, and the loop points. The receiver attaches a file.
- The seed does not carry the content version, the "more" amounts, or
  any history.

## Packages

The compiler enforces the layers.

```
MusicCore        pitch, interval, ChordQuality, Catalog, Instrument     (no dependencies)
DetectorKit      exists today                                           (no dependencies)
PracticeModel    Motif, the part protocols, Target, Pool, Selector,
                 Routine, Slot, SettingDescriptor, MotifValidator, seed  -> MusicCore
PracticeEngine   RoutineRunner, Transport, the evaluators,
                 PitchDetecting, MediaLibrary, ItemStats, AudioRoute,
                 Clock                                                   -> PracticeModel
PracticeStore    RunRecord, AttemptRecord, streak, trends, persistence   -> PracticeModel
App              SwiftUI views, mic, audio playback, YouTube player      -> all
```

- `PracticeModel` cannot import SwiftUI, audio, or storage.
- `PracticeEngine` and `PracticeStore` do not depend on each other. The
  app connects them.
- One adapter in `App` connects `DetectorKit` to `PitchDetecting`.
- The runner reads time from `Clock`, never from the system.
- Definition objects are immutable during a run. All run state is in
  `RoutineRunner`.

## Build Scope

The product owner decided this on 2026-12-22.

- The next build covers the whole model in this doc, with one
  exception.
- The exception is the YouTube integration. `YouTubeSource` and the
  YouTube player wait for a later slice. The `MediaSource` protocol and
  its capability flags ship now, so the later slice adds one class.
- Local audio files and recorded snippets ship in this build.
- The score parts are limited as the Scoring section says: pitch,
  timing, and speed.
- `ChordEvaluator` and chord entry through the mic stay out, as the
  Non-Goals say.
- Designer's call: the Slice 1 probe app stays as a separate target for
  detector tuning. The new app is a second target that uses the same
  `DetectorKit` package.
- Designer's call: the implementation plan orders the work from the
  lowest package to the app, so that each phase ends with passing
  tests: `MusicCore`, `PracticeModel`, `PracticeEngine`,
  `PracticeStore`, then `App`.

## Changes to the Main Spec

- "Tempo: required on every motif" is replaced by the three time bases.
- "If the user does not pass a tempo within the tries, the ramp skips
  the remaining tempos" becomes the `stop` policy. The default is
  `stepDown`.
- A routine holds slots that refer to library motifs, not the motifs.
- The motif lap count becomes the `LapCount` end condition. `Duration`
  is the second end condition.
- "Basic mode uses the placeholder defaults for every gated value"
  applies to new motifs only.
- The open question "which note the grader uses when the user plays
  several notes" is closed by the `Free` time base rules.
- The addendums of the product owner about audio recordings, YouTube
  links, extra iterations, and loose ties to detection are now designed.

## Calls Made by the Designer

The product owner did not decide these. Each one is open to correction.

- A clip with a BPM also stores a beat offset.
- The count-in of a `Clip` motif is in seconds. The default is 2
  seconds, as a named parameter.
- Audible passes and silent passes are two separate numbers.
- A ramp does not apply to a `Free` motif in the MVP.
- The "more" defaults are 2 laps and 1 minute.
- A string or position constraint in a note quiz is shown and not
  graded, as the main spec constraint says.
- A Bluetooth foot pedal is a later second input source for the two
  self-grade commands.

## Left to the Builder

- The persistence method in `PracticeStore`.
- The encoding of the seed, including the type tag of each part.
- The exact formula that turns the last 20 verdicts into a weight.
- The voicing of each chord quality on the instrument.
- The time-stretch method for local audio.
- The method that detects the audio route and its changes.
- The UI of the builder form that the descriptors generate.

## Open Questions

- The exact speed steps, loop behavior, and display rules of the YouTube
  embedded player.
- Whether Slice 1 shows chord detection that is reliable enough for a
  `ChordEvaluator`.
- The open questions of the main spec about scoring stay open.
