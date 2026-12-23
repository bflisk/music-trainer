# Music Trainer — MVP Design

## Intent and Why

Existing guitar/music learning apps (Yousician, Simply Guitar, Rocksmith+)
teach fixed songs. The user wants the opposite: a tool where a guitarist
builds their own custom practice test out of reusable building
blocks called motifs, plays their actual instrument in response (not typed answers, the
way an Apple Shortcuts quizzer would make you type), and gets a pass/fail
or graded result plus metrics on improvement over time. The long-term goal
is a tool other guitarists actually use and share routines with each
other, but the MVP is about proving the core loop works and feels good
for a single player first.

## Slice 1 Comes First

The product owner decided this on 2026-11-30.

- Slice 1 is a detection probe. It comes before every feature in this
  doc.
- The full definition is in `2026-11-30-slice-1-detection-probe.md`.
- Slice 1 detects dyads and chords as a probe only. Polyphonic support
  stays a Non-Goal for the MVP.

## The Routine View Is a List for Now

The product owner decided this on 2026-12-22. If this section conflicts
with other text in this doc, this section wins.

- The circular routine view is not built for now. The product owner
  calls it speculative.
- Every screen uses a basic list view with the most basic SwiftUI
  implementation: `List`, `NavigationStack`, and standard controls.
- No plan designs or builds the loop, the circles, or the drag to
  reorder on the loop until the product owner asks for it.
- This applies to the Goals entry about the circular practice UI, the
  Decided entry "UI: circular main view", the section "Routine view",
  and the two entries about the loop view in "Left to the Builder".

## Goals (MVP)

- A user can build a practice routine out of composable "motifs," each of
  which: gives a prompt, listens to the guitar through the mic, checks
  the response, and produces a pass/fail or graded result.
- At least two motif types work well: (1) note/interval call-and-response
  (app names a note or interval, user plays it, correctness is graded),
  and (2) metronome timing (app sets a tempo, user plays along, timing
  accuracy is graded).
- Grading works reliably for monophonic playing at tempos up to ~180bpm,
  with the latency it takes to feel responsive during practice.
- Each routine carries a streak count and per-motif-type progress metrics
  tracked over time (for example: melodic accuracy and rhythmic accuracy
  trends for a solo-line motif; key/chord-tone adherence as a neutral
  change-over-time metric for an improv motif).
- Each attempt and each routine run produces a numerical score. The score
  system is described in the Scoring section. The medal system is
  deferred (see `2026-11-20-medal-system-deferred.md`).
- A routine is serializable to a compact "seed" string (Minecraft-style),
  even though the UI to actually send/receive a seed between users is not
  built yet. This keeps sharing a near-future addition, not a rearchitect.
- The practice UI is circular: one large loop with small circles along it
  representing motifs, and the loop/motif layout is not static (the user
  can rearrange it).

## Non-Goals (MVP)

- No accounts, login, or note-sequence password authentication. Nothing
  is synced or shared yet; there is no "other user" to authenticate
  against.
- No sharing UI, leaderboards, or any backend/server component.
- No Android build. iOS only (see Approaches).
- No MIDI import in the MVP. Record and edit is the default input method
  (see Decisions From the Grilling Session).
- No AI routine generator in the MVP build. It is an explicitly iPhone-
  only feature layered on later; manual routine building must work
  completely without it.
- No polyphonic playing support in the MVP (monophonic only). Polyphonic
  parsing is real future scope but adds significant pitch-detection
  complexity and is not needed to validate the core loop.
- No general "is this a good improvisation" grading. See Anti-Goals.

## Anti-Goals

- Grading the musical quality of an improvisation (phrasing, taste,
  motif development) is explicitly out of scope, not just deferred. It is
  a genuinely unresolved, fuzzy problem (what makes a solo "good" is
  disputed even among professional musicians), and staying inside a key
  or chord is only a weak proxy for it. An improv motif type should grade
  only what is actually measurable — key/chord-tone adherence, note
  density, rhythmic activity — and must not claim to grade solo quality.
- The app should not become "yet another fixed-song teaching app." Every
  design decision should preserve the user's ability to define their own
  test, not steer toward canned content.

## Constraints

- Must handle monophonic pitch/rhythm detection at tempos up to ~180bpm
  with latency low enough that practicing against it feels responsive,
  not laggy.
- Local-only: all routine data and progress metrics live on-device for
  the MVP. No network dependency for the core loop to work.
- A routine's full definition (motifs, parameters, scoring settings) must be
  representable as serializable data, so that a future seed-string
  export/import does not require redesigning the routine model.
- The AI routine generator (future feature) is gated to newer iPhones
  (on-device Apple Intelligence), and must remain optional: manual
  routine building is a first-class path for everyone, not a fallback.
- The app cannot check which string or fret the user plays. The mic hears
  pitch and level only, and the same pitch exists at several places on the
  neck. A motif can show a position or a string, but the app cannot grade
  it. Position drills depend on the honesty of the player.
- The MVP supports a clean guitar signal only: an unplugged guitar, a
  clean amp with no time-based effects, or a direct input through an audio
  interface. Distortion and time-based effects (delay, reverb, chorus) are
  not supported.

## Approaches Considered

1. **Native, both platforms (Swift/iOS + Kotlin/Android) from day one.**
   Best possible latency on both platforms, most UI control, but roughly
   doubles the engineering work for an MVP that is solo-use only.
2. **Cross-platform framework (Flutter) with native audio modules
   underneath.** One shared UI codebase, but the real-time pitch/rhythm
   engine still needs platform-specific native code either way, so this
   pays a framework-bridging cost on top of the native-audio cost it
   doesn't avoid.
3. **Native iOS only for MVP, Android later.** Single codebase, best
   achievable audio latency, no cross-platform compromise, and consistent
   with the AI generator already being iPhone-only and the MVP having no
   sharing/multi-user surface yet.

**Decision: Approach 3.** The riskiest unknown is whether real-time
grading feels good and fast enough to be worth building on, not whether
it runs on Android. Validate that natively on iOS before paying for a
second platform. Cross-platform or Android becomes a real decision once
sharing and a genuine multi-platform audience are actually on the table.

## Decided

- Platform: native iOS, Swift/SwiftUI.
- Scope: routine builder + live grading loop, local-only, no accounts,
  no sharing UI, no AI generator, monophonic only.
- Motif types to build first: note/interval call-and-response, metronome
  timing accuracy. Treated as the first two implementations of an open,
  pluggable motif-type concept, not an exhaustive list. For the interval
  case, both notes are always played sequentially (melodic), never as a
  simultaneous dyad, so this motif type stays within the monophonic-only
  MVP constraint without needing an exception.
- The improv motif also ships in the MVP, as a motif that produces
  metrics and no points (see Decisions From the Grilling Session).
- Metrics: a global streak count, plus a per-motif-type metric set
  (melodic/rhythmic accuracy for solo-line type; key/chord-tone adherence
  for improv type), tracked over time, not just as a single pass/fail.
  Timed motifs also track timing consistency and mean timing error.
  Prompted motifs also track response speed (see Scoring and Expert
  Review Additions).
- Sharing: deferred, but the routine data model must serialize cleanly to
  a seed string so sharing can be added without a rearchitect. A shared
  seed encodes only the routine's structure and configuration (motifs,
  tempo, lap counts); it never carries any of the sharer's progress,
  streaks, or scores. A routine received
  via seed starts with a clean history for the receiving user. The list
  of seed contents is in Decisions From the Grilling Session.
- UI: circular main view (one loop + small circles for motifs), layout is
  rearrangeable, not static.
- Streak: a calendar-based, per-routine streak. It checks whether the
  user completed the routine on a due day. A completed run has every
  attempt counted, with no minimum score required. A due day with a
  completed run extends the streak. A due day with no completed run
  breaks it. The rules for pause, quit, schedule, and day boundaries are
  in Decisions From the Grilling Session.
- Tempo: required on every motif (not the routine), with a floor
  of 1bpm. There is no tempo-less motif; an "untimed" feel is just a very
  slow tempo, which also resolves what bounds the listening window for
  non-rhythmic motif types like note/interval call-and-response.
- Terms for a routine in progress:
  - A **routine run** is one instance of a user beginning a routine. The
    routine streak tracks it.
  - A **routine lap** is one copy of the routine inside a run. The user
    sets how many laps a run has.
- Laps are nested, not a single flat count:
  - A motif has its own lap count: how many times in a row that
    motif repeats before the routine moves to the next motif.
  - The routine has its own lap count: how many times the entire
    sequence of motifs (each already repeated per its own motif lap count)
    repeats in one run.
  - Example: a motif with a motif lap count of 3 inside a routine with a
    routine lap count of 10 is attempted 30 times in one run.
- Medals: removed from the MVP. See `2026-11-20-medal-system-deferred.md`.
- Motif "done" signal (builder's call): a time-boxed listening window
  sized to the motif's rhythmic unit at the configured tempo, with a
  manual "done" action as a fallback for untimed motifs.
- Metronome/mic conflict (builder's call): the metronome cue is visual
  and/or haptic by default, not an audible click, since an audible click
  played through the phone speaker would bleed into the mic that is
  simultaneously listening for the guitar. An audible click can be
  offered later as an opt-in for users on headphones.
- Grading (placeholder default values): both MVP motif types are graded by
  distance (note/interval by cents off, metronome timing by ms off). The
  score formula is in the Scoring section. The pass rule is in Decisions
  From the Grilling Session. Default cutoffs are roughly ±25 cents and
  ±50ms, explicitly meant to be tuned once real playing data exists, not
  final numbers.
- Metronome-timing motif content: the Rhythm patterns addition replaced
  the earlier builder's call that this motif grades onsets on the beat
  only. The motif now grades onsets against the grid of its rhythm
  pattern.
- Advanced mode: a single global toggle (off by default). It gates three
  things for MVP: (1) toggling off the randomizer's default "exclude the
  immediately previous pick" rule (see Motif Content Model) —
  non-advanced users always get that exclusion on; (2) the gap click and
  the transition type (see Motif Extensions); (3) the ramp progression
  settings (see Motif Extensions, Tempo ramp). More settings may move
  behind this same toggle later, but it stays one toggle, not per-feature
  toggles. The medal-related advanced settings moved to the medal doc.
  The full list of gated settings is in Decisions From the Grilling
  Session.

## Motif Content Model

A motif is one atomic, repeatable musical idea. Combining two
distinct ideas (for example, an ascending line and a descending line)
into a single motif is only valid if they are deliberately authored
together as one fixed target; the routine's sequencing of separate motifs
is the only way to chain distinct ideas, not an implicit feature of any
one motif.

A motif's content is modeled as a **pool** of targets plus a **selector**:

- A **target** is a canonical musical thing to play: a fixed phrase
  (authored by recording and editing, or by TAB or notation entry in the
  edit view), or a procedurally-defined item (for example, "a scale degree
  within a given mode," generalizing the reference `modes.py` script's
  approach).
- A **pool** holds one or more targets. A static motif (always replay the
  same phrase) is the trivial case: a pool of exactly one target, always
  selected. A randomized motif has a pool of two or more targets.
- The **selector** picks one target from the pool per repetition. The
  randomizer is a single, content-source-agnostic mechanism: the same
  selection logic applies whether the pool is procedurally generated
  (scale degrees) or an explicit curated set (several imported MIDI
  tracks), so there is no separate randomizer implementation per content
  type.
- Procedural generators accept per-motif constraint parameters (for
  example, restricting a scale-degree generator to only the notes in C
  Dorian), rather than generating from an unconstrained universal set.
  This generalizes `modes.py`'s fixed Ionian-rotation approach into a
  configurable constraint the motif's author sets.
- Default selector rule: exclude the immediately previous pick (matching
  `modes.py`'s behavior) — on by default, togglable off only in advanced
  mode (see Decided, Advanced mode).
- For MIDI-based pools specifically: a pool item is, from the pool's
  perspective, "a track" — but the user imports a MIDI file and can
  select a sub-region of it to use as that pool item's actual content,
  rather than always using the whole file. Full support for carving
  arbitrary regions out of an imported MIDI file is flagged by the
  product owner as desired core functionality, but may land after MVP;
  the pool/target model should not hardcode "a target is always a whole
  file" so this isn't a rearchitect later.
- MIDI import and MIDI sub-region selection are out of the MVP. The
  product owner decided this on 2026-11-25.
- The note/interval motif type has two independent prompt-delivery
  toggles, both using the identical cents-off grading
  already defined — grading is always based only on the note the user
  ends up playing, never on whether they separately stated or identified
  the interval:
  - **Reference tone**: on/off — whether the app audibly plays the root
    note before the prompt.
  - **Target disclosure**: named (the app states the target, for example
    "major third above," and the user must find and play it) vs. blind
    (no name is given, so the user must identify the interval by ear,
    using the reference tone if one is enabled, and then play it).

## Motif Extensions

The product owner approved these additions after a review of the motifs
from the view of an expert guitarist.

- **Tempo ramp.** A motif can change its tempo across its attempts
  instead of holding one fixed tempo. Two ramp modes exist, and the user
  picks one per motif:
  - **Ramp as the goal.** The tempo steps up only after the user
    passes the current tempo. The headline result of the motif is the
    highest tempo that the user played clean. The score uses a tempo
    multiplier (see Decisions From the Grilling Session, Ramp scoring).
  - **Ramp as a schedule.** The tempo steps up after a set number of
    attempts, pass or fail. Each attempt gets a score by the normal
    grading, times its tempo ratio.
- **Ramp as the goal: progression rules.**
  - An attempt passes if at least 85% of its notes are clean (see
    Decisions From the Grilling Session, Pass rule).
  - Basic mode: the user must pass three attempts in a row at one tempo
    to advance to the next tempo. The user gets 10 tries per tempo.
  - Basic mode: one global set of cents and ms thresholds defines a pass.
    It applies to every motif that needs those thresholds.
  - Advanced mode: the user sets the number of passes that advance the
    tempo.
  - Advanced mode: the user can turn off the "in a row" rule, so that the
    passes can be separate.
  - Advanced mode: the user sets the number of tries per tempo.
  - Advanced mode: the user sets cents and ms thresholds for each ramp.
  - The motif lap count does not limit the ramp. The lap count sets how
    many times the whole ramp repeats.
  - If the user does not pass a tempo within the tries, the ramp skips
    the remaining tempos in the current routine lap.
  - The ramp restarts at its start tempo on every routine lap.
- **Ordered selector.** The selector supports ordered progressions in
  addition to random selection. The app ships pre-made progressions for
  the common musical frameworks, for example the circle of fourths. The
  selector is extensible: the developer can add built-in progressions,
  and the user can create and save custom progressions.
- **Rhythm patterns.** A motif can carry an editable rhythm pattern. The
  backend must support full rhythmic variation inside a motif:
  subdivisions, rests, accents, and swing. This replaces the earlier
  builder's call that the metronome motif grades onsets on the beat only.
- **Gap click.** The metronome cue stops for a set number of bars and the
  app grades whether the user held the tempo. Advanced mode gates this
  option. The grading rule is in Decisions From the Grilling Session,
  Gap click.
- **Transition and count-in between motifs.** A count-in always occurs
  between motifs. The user sets the number of transition bars. If the two
  motifs have different tempos, the transition is either continuous (for
  example, a gradual change from 120 to 140 bpm) or discrete (an
  immediate change). Advanced mode gates the choice of transition type.
  The default is discrete, with a count-in at the tempo of the next motif.
  The default is 1 transition bar. The first motif of a run also gets a
  count-in.
- **Blind disclosure for phrases.** The app plays a phrase and the user
  plays it back by ear. The product owner accepted this feature. It is
  an option on the phrase motif (see Decisions From the Grilling Session,
  Phrase disclosure).

Advanced mode now also gates the gap click, the transition type, and the
ramp progression settings.

## Expert Review Additions

The product owner approved these additions on 2026-11-24 after a second
review from the view of a session guitarist. The scoring changes from this
review are in the Scoring section.

- **Time signature and click pattern.** Every motif has a time signature.
  The default is 4/4. The author can set the beat grouping inside a bar,
  for example 7/8 as 2+2+3. The author can set the cue of each beat to on,
  off, or accent, for example a cue on beats 2 and 4 only. Tempo counts the
  beat unit of the time signature, for example the quarter note in 4/4 or
  the dotted quarter note in 6/8. Builder's call: the count-in uses the
  time signature of the motif that follows it.
- **Pattern length against bar length.** A rhythm pattern can have a
  length that differs from the bar length. The pattern then shifts against
  the bar line. For example, a group of five eighth notes repeats over
  4/4. The pattern grid defines the target times.
- **Harmonic context.** A motif can carry a chord progression and a key.
  The progression is a list of chord symbols, each with a length in beats.
  It is part of the motif configuration, so the seed carries it. The
  progression has four uses:
  1. The practice screen shows the current chord. The chord changes follow
     the tempo.
  2. A procedural target can refer to the current chord, for example "the
     third of the current chord". With this, an arpeggio or a guide-tone
     line follows the chord changes.
  3. The chord-tone adherence metric of the improv type is graded against
     the current chord.
  4. The app can play the chords as audible backing (see Backing audio).
- **Backing audio.** Audible backing is off by default. This matches the
  metronome decision, because sound from the phone speaker bleeds into the
  mic.
  - With headphones, the user can turn on audible backing. No sound
    reaches the mic.
  - Inverting the phase of the backing signal does not cancel it. The
    signal reaches the mic after the speaker, the room, and the mic change
    its delay, level, and shape. To cancel it, the app needs an adaptive
    echo canceller. It estimates that path and subtracts the backing from
    the mic signal.
  - The iOS voice processing unit contains an echo canceller. It also
    applies automatic gain control and noise suppression. It is tuned for
    speech and can remove sustained guitar notes. Its gain control
    conflicts with the grading of dynamics and note length.
  - Builder's call: build a prototype of the speaker mode before the MVP
    commits to it. Use an adaptive filter on the raw mic signal. The speaker
    mode ships only if the pitch tracker still hears the guitar clearly
    while the backing plays.
- **Transposition.** A motif can bind a transposition set to a target.
  Each target in each key becomes one pool item, so the selector works
  unchanged and the author does not write copies. The transposition set
  reuses the ordered progressions of the selector, for example all 12 keys
  or the circle of fourths. The playable range of the instrument is a named
  parameter. Its default is E2 to E6. If a transposed note falls outside
  the range, the app moves the whole phrase by one octave. If the phrase
  still does not fit, the app skips that key and records the skip.
- **Sight-reading.** A motif can show its target as standard notation or
  TAB. The user picks one per motif. The preview is a number of beats
  before the listening window opens. A preview of 0 beats means that the
  target appears when the attempt starts. The user plays each target once,
  with no retry. The target comes from a pool or from a random phrase
  generator. The generator builds a phrase from constraints: the key or
  scale, the pitch range, the number of notes, and the allowed note values.
- **Response speed.** For every prompted attempt, the app records the
  response time. The response time is the time from the end of the prompt
  to the first onset inside the cents range. The app tracks the trend of
  the response time per motif type as a progress metric. The speed part in
  the Scoring section can also turn the response time into points. This
  helps with fretboard knowledge drills.

## Scoring

Each motif type computes its own score. A score is a number. Higher is
better. This score system replaces the medal system.

- The score of one note is the sum of its score parts. The parts are
  independent. A note earns the points of one part even if it fails
  another part. The score of an attempt is the sum of its note scores,
  minus the extra-note penalties.
- Each motif type sets which parts it uses. A part with 0 points is off.
- **Pitch part (cents), binary.** A note has one or more pitch check
  points. A plain note has one check point. The app measures it after a
  settle time that follows the onset. If the played pitch is inside the
  cents range at every check point, the note earns +P points. Otherwise
  the note earns 0 points.
- **Pitch contour.** A bend or a vibrato gives a note a pitch contour.
  The pitch tracker must follow the pitch over time, not only at the onset.
  - A bend has one check point for each target pitch that the author sets,
    for example the start pitch and the arrival pitch. Each check point has
    its own time window.
  - A vibrato note passes when its center pitch is inside the cents range
    and its rate and depth are inside the rate range and the depth range.
  - The author enters a contour in TAB or notation.
- **Timing part (ms), continuous up to a point.** The target time of a
  note is its beat position plus the timing offset of the motif. The
  offset is signed. A negative offset means ahead of the beat. A positive
  offset means behind the beat. The default is 0 ms. If the note onset is
  inside the full-score window, the note earns the maximum, T points.
  Outside that window, the points fall continuously as the onset gets
  farther from the target time.
- **Duration part (ms), continuous up to a point.** Each note has a target
  length. The length comes from the note value and the articulation
  setting: full value, staccato, or legato. If the played length is inside
  the full-score window, the note earns the maximum, D points. Outside
  that window, the points fall continuously.
- **Dynamics part, binary.** Each note in a rhythm pattern has a level
  class: ghost, normal, or accent. The app measures the level of each
  played note relative to the median level of the attempt. If the relative
  level is inside the range of its class, the note earns +Y points. This
  part grades the contrast between notes, not the absolute volume. A
  pattern with one level class has no dynamics part.
- **Speed part (ms), continuous up to a point.** This part applies to
  prompted notes, which have no target time on the beat. It uses the
  response time from the Response speed addition. If the response time is
  inside the full-score window, the note earns the maximum, S points.
  Outside that window, the points fall continuously. If no onset inside the
  cents range occurs in the listening window, the note earns 0 points.
- **Extra-note penalty.** An onset that matches no target note inside the
  match window is an extra note. An onset during a rest is an extra note.
  Each extra note costs E points. A missing target note earns 0 points in
  every part. The note/interval motif sets E to 0 by default, because the
  user can search for the note before the final note.
- **Timing metrics.** These metrics are not score parts. For every timed
  attempt, the app computes the mean ms error and the standard deviation of
  the ms error. The mean is measured against the beat. It shows whether the
  user plays ahead of or behind the beat. The standard deviation measures
  consistency and ignores a constant offset. The app tracks both metrics
  over time per motif type.
- Every number is a named parameter: the cents range, the settle time, P,
  T, D, Y, S, E, the sizes of the full-score windows, the match window,
  the timing offset, the level ranges, and the shape of each fall. No
  number is hardcoded, so the owner can tune them later.
- Default values are placeholders. Tune them with real playing data.

## Decisions From the Grilling Session

The product owner made these decisions on 2026-11-25 in a grilling
session. The questions came from the view of a session guitarist. If a
decision here conflicts with older text, this section wins.

### Pass rule

- An attempt passes if at least 85% of its notes are clean. Advanced mode
  can change the percentage.
- A note is clean if its pitch is inside the cents range and its onset is
  inside the ms window. Duration, dynamics, and speed affect the score
  only. Advanced mode can add them to the pass rule.
- A missing note is not clean.
- The pass percentage is the number of clean notes divided by the sum of
  the target notes and the extra notes.

### Ramp scoring and parameters

- The author sets the start tempo, the end tempo, and the step size in
  bpm. The default step size is 4 bpm. The default end tempo is the start
  tempo plus 40 bpm. A ramp never goes above 180 bpm. If whole steps do
  not reach the end tempo, the last step ends at the end tempo. Advanced
  mode sets the step size per ramp.
- **Ramp as the goal.** The headline result is the highest clean tempo in
  bpm. The app shows it and tracks it over time as a progress metric. It
  is not part of the score.
  - The raw score is the score of the best attempt at the highest clean
    tempo.
  - The multiplier starts at 1. Each passed tempo step adds the tempo gain
    divided by the start tempo. After the ramp, the multiplier equals the
    highest clean tempo divided by the start tempo.
  - The final score is the raw score times the multiplier. The app
    computes it at the end of the motif.
  - If the user never passes the start tempo, the multiplier is 1. The raw
    score is the best attempt at the start tempo.
- **Ramp as a schedule.** The user sets the number of attempts at each
  tempo step. The default is 1 attempt per step. The score of each attempt
  is its raw score times its tempo ratio (its tempo divided by the start
  tempo). The motif score is the sum of the attempt scores.
- **Repeated ramps.** The motif lap count and the routine lap count repeat
  the ramp. Each repetition produces its own final score. The motif score
  for the run is the sum of those scores. Each repetition starts at a
  multiplier of 1.

### Tuning and calibration

- Each routine has a tuning setting: a transposition in semitones and a
  reference pitch in Hz. The app shifts all targets by that amount and
  grades in cents against the shifted pitch. The playable range follows
  the tuning.
- Before a run, the user plays the six open strings in sequence. The app
  compares the six pitches with the open-string pitches of the routine
  tuning:
  - If all six pitches share a common offset inside a tolerance of 10
    cents, the app sets the reference pitch of the run to that offset.
  - If one string differs from the common offset by more than the
    tolerance, the app names that string and asks the user to retune. The
    run does not start until the user retunes or confirms.
  - If the six pitches match a different tuning that the app knows, the
    app offers to switch the routine tuning. The app never switches by
    itself.
  - The calibration applies to the run only. It does not change the saved
    routine.
  - The tolerance is a named parameter.
- The calibration also checks the signal. If the pitch of the open strings
  is unstable or the signal is very noisy, the app warns the user and
  suggests that the user turn off effects or move the phone.

### Latency

- For wired and built-in audio, the app uses the output delay that iOS
  reports.
- For Bluetooth audio, the user taps along with the cue for 8 beats. The
  app stores the mean offset for that device. The app shows a warning
  until the user calibrates the device.
- A manual offset in the settings stays available as a fallback.
- The app shifts the target times by the compensation.

### Pitch tracker requirement

- The requirement is sixteenth notes at 180 bpm, which is 12 notes per
  second, across the playable range from E2 up.
- The settle time is a named parameter with a maximum of 40 ms. The
  tracker must give a stable pitch inside that time for every note.
- The builder tests the low E string first, because it is the hardest
  case.
- If the tracker cannot meet the requirement, this doc changes the
  requirement. The app does not silently grade wrong notes. The builder
  shows a warning for a motif that exceeds the tracker limit.

### Supported signal

- The signal rules are in the Constraints section.
- The app follows the system input. It does not build its own audio device
  picker.
- A direct input is the best path for backing audio, because the signal
  path never leaks to the mic.

### Repetition pacing

- Each motif sets the rest beats between repetitions. The default is 1 bar
  for a randomized motif and 0 for a static motif, so a static drill loops
  without a gap.
- The next target shows during the final bar of the current repetition.
  This is the same preview as in the sight-reading addition.

### Onset matching

1. An onset matches its nearest target note if the distance is inside the
   match window.
2. If the nearest target note is farther than the match window, the onset
   is an extra note.
3. Each target note matches at most one onset. If two onsets compete for
   one target note, the nearest onset matches and the other onset is an
   extra note.
4. If two target notes are at exactly the same distance, the onset matches
   the earlier note.

### Octave rules

- **Named note without an octave.** The grader accepts any octave inside
  the register range of the motif. The register range is a named
  parameter. Its default is the playable range. The grader folds the
  error to the nearest octave. The prompt shows the register range.
- **Interval.** The grader accepts only the exact interval size, in the
  prompted direction, from the reference tone. A compound interval, such
  as a tenth, is a different prompt.
- **Notated phrase.** The grader requires the exact octave.

### Reference tone and playback guard

- The listening window opens when the playback of a reference tone or a
  phrase ends. The app ignores onsets during a guard time. The default is
  200 ms. The guard time is a named parameter.
- An onset inside the guard time is ignored. It does not count as an extra
  note.
- The response time for the speed part starts at the end of the playback,
  not at the end of the guard time.
- If the audio output is a headphone route, the guard time is 0.

### Authoring

- Record and edit is the default input method. The user plays the lick
  against the count-in and the click. The app quantizes the onsets to the
  rhythm grid and shows the notes. The user edits pitch, position, and
  length, and confirms.
- The edit view shows the lick as standard notation or as TAB. The user
  switches between them. TAB entry stays for beginners. The user can also
  enter notes by hand in the edit view.
- During editing, the user can play the lick back. A simple guitar sound
  emulator makes the sound. The emulator plays the pitch, not the
  position.
- A target note stores a pitch, plus an optional string and fret.
  - The pitch is required. Grading uses the pitch.
  - For a recorded note, the app picks the position that gives the least
    hand movement from the previous note, inside the playable range and
    the routine tuning. The app marks that position as "auto".
  - If the user edits a position in TAB, the position becomes "pinned".
    The app does not change a pinned position when the user edits other
    notes.
  - If the user edits a pitch in notation, the app recomputes the position
    for that note unless it is pinned.
  - With a pitch contour, the position is the position of the fretted
    note before the bend.
  - The seed carries pitch and position.

### Improv motif

- The improv motif ships in the MVP. It produces no points.
- The app records adherence, note density, and rhythmic activity as
  metrics that show change over time. The app does not label a higher or a
  lower value as better or worse.
- An improv attempt counts for the streak under the participation rule.
  It adds 0 points to the routine score.

### Phrase disclosure

- The phrase motif has a disclosure setting: shown, heard, or both. The
  sight-reading preview covers "shown".
- With "heard", the app plays the phrase with the guitar sound emulator.
  The user can limit the number of plays. The default is 2 plays.
- The user plays the phrase after the last playback ends. The listening
  window equals the phrase length at the tempo, plus the count-in.
- Grading does not change.
- The note/interval motif and the phrase motif share one disclosure idea:
  named or shown versus blind.

### Gap click

- The grid continues during the gap. The timing part grades each note
  against that grid.
- For each gap, the app fits a straight line through the ms errors of the
  notes against the time inside the gap. It converts the slope into a
  tempo change in bpm. A positive number means that the user sped up.
- The app shows the drift after the gap and stores it. The drift is a
  metric, not a score part.
- The drift metric needs at least 8 notes in the gap. The minimum is a
  named parameter.
- After the gap, the cue returns. The grid stays fixed.

### Swing

- A motif has a swing ratio. It is the percentage of the beat where the
  second note of a pair falls. The default is 50%, which is straight.
- The motif sets which subdivision swings: eighth notes or sixteenth
  notes. The default is eighth notes.
- The target times of the swung notes come from the swung grid.
- The timing offset stays separate. It moves the whole grid. Swing changes
  only the position of the off-beat notes.
- The seed carries the swing ratio and the subdivision.

### Transposition and the ordered selector

- The order is target by target. The user drills one lick in all keys
  before the next lick.
- The selector continues across routine laps. It does not restart. After
  the last item, it begins again at item 1.
- The random selector also continues. The rule "exclude the previous pick"
  applies to the pair of target and key.
- A ramp is different. It restarts at its start tempo on every routine
  lap.

### Routine view

- The position of a circle on the loop is its place in the sequence. The
  sequence runs clockwise from the top. Dragging a circle to a new
  position reorders the routine.
- One trip around the loop is one routine lap.
- Each circle shows the motif type as an icon, the tempo, and the motif
  lap count. Tapping a circle opens its settings.
- The center shows the routine lap counter and the run status.
- During practice, the current circle is highlighted. A finished circle in
  the current lap is filled. At the end of the lap, the circles clear.
- A circle for a ramp motif shows the current tempo of the ramp.
- The user adds a motif with a plus button on the loop. The user removes a
  motif with a long press.

### Transition and count-in

- The default transition is discrete. The count-in plays at the tempo and
  in the time signature of the next motif. The default is 1 bar.
- The same count-in applies at the start of the run, at the start of each
  routine lap, and when a ramp restarts. A repetition inside a motif uses
  the rest beats from Repetition pacing, not a count-in.
- Advanced mode adds the continuous option.

### Advanced mode settings

- **Basic mode.**
  - Tempo, time signature, and the lap counts.
  - Rhythm pattern and count-in bars.
  - Chord progression, transposition set, and key.
  - Sight-reading, with the preview beats.
  - Ramp start tempo and end tempo. In schedule mode, the attempts per
    step.
  - Routine tuning and the six-string calibration.
  - Audible click and audible backing through headphones.
  - Reference tone and target disclosure.
- **Advanced mode.**
  - The pass percentage and the ramp step size.
  - The ramp progression settings that the doc already gates.
  - The click cue per beat and the timing offset.
  - Which score parts a motif uses, and the values of P, T, D, Y, S, E,
    the windows, and the match window.
  - The articulation setting for the duration part, and the level classes
    for the dynamics part.
  - The speaker mode for backing audio, if the prototype ships it.
  - The gap click, the transition type, and the exclusion rule.
- Basic mode uses the placeholder defaults for every gated value.

### Streak, pause, and schedule

- A run is complete when every attempt counts. An attempt counts if the
  app detects at least one onset in its listening window. The score does
  not matter. A ramp that ends early because the user fails a tempo is
  complete.
- The user can pause at any time. A pause voids the attempt in progress.
  The attempt gets no score and no stored data. The run resumes at the
  start of that attempt, with a count-in.
- A run with a pause is marked "paused" in the history. It has no run
  score. The score of each attempt that finished stays in the history for
  the trend metrics. A paused run that the user finishes counts for the
  streak.
- A quit run does not count for the streak. The user starts a new run. The
  app does not save the position of a quit run.
- If the app is killed or a phone call interrupts it, the app treats this
  as a pause. The user can resume within 30 minutes. After 30 minutes, the
  run ends as a quit. The 30-minute time is a named parameter.
- A run counts for the calendar day on which it started. The app stores
  the local calendar date of the device at the start, with no later
  correction.
- Each routine has a schedule. The default is every day. The user can pick
  the weekdays on which the routine is due. A day that is not due does not
  break the streak and does not extend it. A completed run on a day that
  is not due stays in the history.
- The schedule is player data. The seed does not carry it.

### History

- For every attempt, the app stores the raw measurements of each note: the
  target note, the cents error at each check point, the ms error, the
  played length, the relative level, the response time, and the extra
  notes. The app stores no audio.
- The app also stores the score parameter values that were active at that
  time, and the score that it computed.
- Trend views recompute scores from the raw measurements with the current
  score parameters. The user can switch to the stored scores.
- The user can erase the history of one routine, or all history.

### Seed

- **The seed carries (routine data).**
  - The sequence of motifs, the lap counts, and the tempo of each motif.
  - Time signature, beat grouping, click pattern, and rhythm patterns.
  - Targets and pools, including authored phrases with pitch, optional
    position, and contours.
  - Chord progressions, keys, and transposition sets.
  - Ramp settings, the pass percentage, and the sight-reading preview.
  - The routine tuning.
  - The score parameters.
  - A seed format version number. A receiver with an older app refuses a
    seed that it cannot read.
- **The seed does not carry (player and device data).**
  - History, streaks, and scores.
  - The calibration and the latency compensation.
  - The advanced mode toggle. A receiver in basic mode can run a routine
    that uses advanced settings. The app shows those settings as
    read-only.
  - The schedule, the audio route choices, and the headphone setting.

### Limits

- A routine has no maximum number of motifs for now.
- The maximum lap count is 99 for a motif and 99 for a routine.
- The maximum length of an authored phrase is 64 notes.
- The maximum size of a seed is a named parameter. If a seed exceeds it,
  the builder shows the largest motif and says that the routine cannot be
  shared. The user can keep editing the routine.
- The builder shows an estimate of the run duration. It computes the
  estimate from tempo, bars, laps, ramps, and count-ins. It shows a
  warning if the estimate is more than 60 minutes. The warning does not
  block the run.
- All numbers are named parameters. None is hardcoded.

## Open Questions

- How to compare scores between routines with different numbers of
  motifs and different difficulty. The product owner left this open on
  purpose.
- The shape of the timing score fall, and the distance at which it
  reaches 0 points.
- Which score parts each motif type uses by default. For example, whether
  the note/interval motif also uses the speed part.
- Whether the score of an attempt has a floor of 0 after the extra-note
  penalties.
- Whether the timing consistency metric also feeds the score.
- Which note the grader uses when the user plays several notes in one
  note/interval attempt: the last onset, or the first onset inside the
  cents range.
- How reliably the app can detect the end of a decaying plucked note. The
  duration part depends on it.
- Whether the speaker mode of the backing audio works well enough to ship.
- Proposed motifs not yet accepted or rejected: chord-change motif,
  generated pattern motif, timed motif, and rest motif. The random phrase
  generator of the sight-reading addition can cover the generated pattern
  motif.

## Deferred Problems

The product owner put these problems in a bin for later. They are not in
the MVP and have no design yet.

- **Articulation detection.** The app cannot tell a picked note from a
  hammer-on, a pull-off, or a slide. Legato drills and alternate-picking
  drills grade the same. The product owner considers this very difficult
  to solve.
- **Per-note timing offsets.** The swing ratio covers swing. A funk push
  or pull on one note needs an offset for that note. The MVP has none.
- **Distortion and time-based effects.** The app supports a clean signal
  only (see Constraints).
- **MIDI import.** MIDI import and MIDI sub-region selection are out of
  the MVP.

## Left to the Builder

- The exact set and parameters of logical building blocks available for
  constructing a motif or routine (conditionals, loops, branching) beyond
  "motif types are pluggable" — this is still open ideation for the
  product owner and should be designed iteratively, starting from the
  two known motif types.
- The specific pitch-detection and rhythm-analysis algorithms/libraries
  (for example, autocorrelation-based pitch tracking, YIN, or an
  off-the-shelf framework) and the exact latency budget.
- Concrete UI/interaction design for the circular routine view, the
  routine builder, and how a user rearranges motifs.
- The exact data model and encoding scheme for the future seed string
  (only the constraint that one must be possible, not its format).
- Local persistence approach (for example, on-device database or file
  storage) for routines and progress history.
- The sensitivity of onset detection. String noise and ringing must not
  count as extra notes, because the extra-note penalty makes a false
  onset cost points.
- The method that detects the end of a note for the duration part.
- The mic settings. Grading of dynamics needs the system gain control off,
  so that the level of each note stays comparable.
- The continuous pitch tracking that the pitch contour needs, and the
  value of the settle time.
- The prototype of the speaker mode for backing audio (see Backing audio).
- How the loop view shows many circles, because a routine has no maximum
  number of motifs. The circles can scale down, or the loop can scroll.
- The quantization of a recorded lick to the rhythm grid, and the
  position heuristic for recorded notes.
- The simple guitar sound emulator for playback.

## Addendums by project owner. To be incorporated later.
- The function of the app should not be tied too strongly to the note detection algorithm. The ceiling of algorithm function will 
  still be below the necessary nuance for many applications.
- There should be functionality to have audio recordings instead of musical notation. These recordings could be cycled through randomly or they could be sequential.
  The purpose of them is to allow the user to practice specific snippets of tracks repeatedly, if they are learning a song.
- A user should be able to manually add iterations to a motif during a routine, if they wish to practice more at a motif in the moment.
- Before planning implementation, all types of practice should be thought about.
- Potential functionality: The user should be able to input a youtube link with a timestamp and duration. This then can act like an audio snippet that loops. 
  This reduces friction for the user to be able to practice from a video they just watched.