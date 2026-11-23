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
  trends for a solo-line motif; key/chord-tone adherence trend for an
  improv motif).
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
- Metrics: a global streak count, plus a per-motif-type metric set
  (melodic/rhythmic accuracy for solo-line type; key/chord-tone adherence
  for improv type), tracked over time, not just as a single pass/fail.
- Sharing: deferred, but the routine data model must serialize cleanly to
  a seed string so sharing can be added without a rearchitect. A shared
  seed encodes only the routine's structure and configuration (motifs,
  tempo, lap counts); it never carries any of the sharer's progress,
  streaks, or scores. A routine received
  via seed starts with a clean history for the receiving user.
- UI: circular main view (one loop + small circles for motifs), layout is
  rearrangeable, not static.
- Streak: a calendar-based, per-routine streak. It checks only whether
  the user completed the routine (finished all configured laps) on a
  given day, with no minimum score required. Consecutive days of
  completion extend it; a day with no completion breaks it.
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
  score formula is open (see Open Questions). Default pass cutoffs are
  roughly ±25 cents and ±50ms, explicitly meant to be tuned once real
  playing data exists, not final numbers.
- Metronome-timing motif content (builder's call, MVP scope): grades the
  timing of note onsets against the beat only (any pitch), not a
  specific rhythm pattern or line. Pattern-specific timing motifs are a
  future extension, not MVP.
- Advanced mode: a single global toggle (off by default). It gates three
  things for MVP: (1) toggling off the randomizer's default "exclude the
  immediately previous pick" rule (see Motif Content Model) —
  non-advanced users always get that exclusion on; (2) the gap click and
  the transition type (see Motif Extensions); (3) the ramp progression
  settings (see Motif Extensions, Tempo ramp). More settings may move
  behind this same toggle later, but it stays one toggle, not per-feature
  toggles. The medal-related advanced settings moved to the medal doc.

## Motif Content Model

A motif is one atomic, repeatable musical idea. Combining two
distinct ideas (for example, an ascending line and a descending line)
into a single motif is only valid if they are deliberately authored
together as one fixed target; the routine's sequencing of separate motifs
is the only way to chain distinct ideas, not an implicit feature of any
one motif.

A motif's content is modeled as a **pool** of targets plus a **selector**:

- A **target** is a canonical musical thing to play: a fixed phrase
  (authored via TAB entry, standard notation entry, MIDI import, or
  played into the mic and auto-transcribed for the user to confirm or
  edit), or a procedurally-defined item (for example, "a scale degree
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
    passes the current tempo. The result of the motif is the highest tempo
    that the user played clean. The score comes from that tempo.
  - **Ramp as a schedule.** The tempo steps up on every attempt, pass or
    fail. Each attempt gets a score by the normal grading.
- **Ramp as the goal: progression rules.**
  - An attempt passes if every threshold that the motif type uses is
    met together. A motif type that uses cents and ms must meet both.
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
  option.
- **Transition and count-in between motifs.** A count-in always occurs
  between motifs. The user sets the number of transition bars. If the two
  motifs have different tempos, the transition is either continuous (for
  example, a gradual change from 120 to 140 bpm) or discrete (an
  immediate change). Advanced mode gates the choice of transition type.
  Builder's call: the first motif of a run also gets a count-in.
- **Blind disclosure for phrases.** The app plays a phrase and the user
  plays it back by ear. The product owner accepted this feature. Its
  place is undecided: a separate motif type, or an option on an existing
  motif type.

Advanced mode now also gates the gap click, the transition type, and the
ramp progression settings.

## Scoring

Each motif type computes its own score. A score is a number. Higher is
better. This score system replaces the medal system.

- Each note carries a cents error and an ms error. The score of one note
  is the sum of two parts: a pitch part and a timing part. The two parts
  are independent. A note earns timing points even if its pitch is wrong,
  and the reverse. The score of an attempt is the sum of its note scores.
- **Pitch part (cents), binary.** If the played note is inside the cents
  range, the note earns +P points. If it is outside the range, it earns 0
  points.
- **Timing part (ms), continuous up to a point.** If the note onset is
  inside the full-score window, the note earns the maximum, T points.
  Outside that window, the points fall continuously as the onset gets
  farther from the target time.
- Every number is a named parameter: the cents range, P, T, the size of
  the full-score window, and the shape of the fall. No number is hardcoded,
  so the owner can tune them later.
- Default values are placeholders. Tune them with real playing data.

## Open Questions

- How to compare scores between routines with different numbers of
  motifs and different difficulty. The product owner left this open on
  purpose.
- The shape of the timing score fall, and the distance at which it
  reaches 0 points.
- Which score parts each motif type uses. For example, whether the
  note/interval motif also has a timing part.
- Ramp as the goal: how the highest clean tempo becomes a score, and what
  score a routine lap earns if the user never passes the start tempo.
- Ramp as the goal: the tempo step size and the end tempo.
- The default transition type for users without advanced mode.
- Where blind disclosure for phrases lives.
- Proposed motifs not yet accepted or rejected: chord-change motif, pitch
  contour motif (bends, vibrato), generated pattern motif, timed motif, and
  rest motif.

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
