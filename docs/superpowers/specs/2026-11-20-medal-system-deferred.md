# Music Trainer — Medal System (Deferred)

## Status

The product owner removed the medal system from the MVP design on 2026-11-20.
The owner prefers a numerical score system. A score fits incremental
improvement, a future leaderboard, and fewer decisions that do not concern
musical repertoire.

This doc keeps every medal decision from the design doc so that the owner can
review them later and decide whether to include them. Nothing here is part of
the MVP.

The design doc is `2026-11-19-music-trainer-design.md`.

## Terms

- **Motif:** the new name for a logical unit and for a step. The owner chose
  this term on 2026-11-20. This doc keeps the original word "unit" where it
  quotes the design doc.
- **Routine run:** one instance of a user beginning a routine. The routine
  streak tracks it.
- **Routine lap:** one copy of the routine inside a run. The user sets how many
  laps a run has.

## Decisions removed from the design doc

### Goal

- Routines support user-set or AI-recommended Bronze/Silver/Gold thresholds.

### Medals

- Each logical unit earns its own Bronze/Silver/Gold per run. The routine's
  overall medal for a run is the weakest of its units' medals (one Bronze unit
  caps an otherwise-Gold routine at Bronze). The product owner flagged this
  weakest-link rule as provisional.

### Medal tiering by step kind

- Binary step types (flat pass/fail, no graded score) can only resolve to Gold
  (pass) or Bronze (fail). Silver is not reachable.
- Graded step types (those with a continuous result, such as cents-off or
  ms-off) bucket into Bronze/Silver/Gold via configurable threshold ranges.

### Medal aggregation modes

How a unit's per-attempt results (across its unit-laps) resolve into that
unit's medal for the run is user-configurable, with four modes: best run,
worst run, average run, and "lock-in streak of N". Advanced mode gates the
choice. Users who never open advanced settings get "best run".

- **Lock-in streak of N:** the unit earns a tier (for example, Gold) once it
  achieves N consecutive attempts at that tier. The streak window resets at
  every routine-lap boundary. It only counts consecutive successes within one
  routine lap's worth of that unit's attempts. Once achieved within a routine
  lap, it is locked in for the run and later laps do not revoke it.
- A lock-in streak of N is only achievable if the unit's own lap count is at
  least N. The routine builder must reject a lock-in streak threshold greater
  than the unit's lap count.
- The word "streak" here is unrelated to the routine-level completion streak.

### Grading buckets

- Both MVP step types are graded by distance (note/interval by cents off,
  metronome timing by ms off), bucketed into Bronze/Silver/Gold by threshold
  cutoffs that are configurable per logical unit. Default cutoffs are roughly
  ±25 cents and ±50 ms, to be tuned with real playing data.

### Advanced mode items that were medal-related

- Choice of medal aggregation mode per unit.
- Editing a unit's own Bronze/Silver/Gold cents/ms threshold cutoffs.

### Streak

- The routine completion streak checked only completion, "with no minimum
  medal required". That phrase no longer applies.

### Tempo ramp

- **Ramp as the goal:** the result of the unit is the highest tempo that the
  user played clean. The medal comes from that tempo.
- **Ramp as a schedule:** each attempt gets a medal by the normal grading, and
  the aggregation mode of the unit combines them.

### AI recommendation

- How Bronze/Silver/Gold thresholds are computed when "AI-recommended"
  (deferred until the AI generator is built) versus user-set.

### Seed

- The seed excluded the sharer's earned medals. Scores replace medals in that
  rule.

## Decisions made in the grilling session on 2026-11-20

The owner made these medal decisions before scrapping the system.

- **Ramp as the goal, medal mapping:** tempo thresholds. The author sets Silver
  and Gold tempos. Bronze means the user passed the start tempo. The medal
  comes from the highest clean tempo.
- **Ramp as the goal, final medal:** the highest medal that the user reached on
  the ramp motif across all routine laps is the medal for the run. This is the
  "best run" mode. The owner did not say whether the other aggregation modes
  apply to ramps.
- **Open:** what a routine lap contributes when the user fails at the start
  tempo and never reaches a clean tempo.

## Open questions for the medal system

- Whether to include medals at all, next to or instead of scores.
- Whether the weakest-link rule for the routine medal stays.
- Whether the four aggregation modes apply to ramps as the goal.
- What a lap contributes when the user never passes the start tempo.
