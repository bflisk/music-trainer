Music Trainer — Architecture Overview (Phase 4A)
Date: 2026-12-23

Status: Draft Architecture for Development

Context: Based on the implementation plan defined in 2026-12-22-plan-4a-practice-loop-design.md and the object model in 2026-12-22-motif-architecture-design.md.

1. High-Level System Overview
The Music Trainer is a native iOS application designed for guitar practice. The current development phase (Plan 4A) focuses on establishing the Practice Loop: connecting audio hardware (mic/speaker) to the user interface via a time-based audio engine.

Core Capabilities (Phase 4A)
Practice Loop: A live practice session where the app prompts the user (audio/visual) and grades their mic input in real-time.
Detection: A dual-detector system (Fast/Monophonic and Slow/Polyphonic).
Evaluation: A protocol-based scoring system (Pitch, Timing, Speed).
Persistence: Local JSON storage for history and streaks.
Constraints
Platform: Native iOS (Swift/SwiftUI), iOS 17 minimum.
Audio: AVAudioEngine with one session for playback and recording. No external frameworks.
Scope: MVP supports monophonic detection and local routines only. No backend, no accounts, no Bluetooth calibration, no YouTube.
Data: All routine data and progress history are stored locally.
2. Package Structure & Dependencies
The codebase is split into distinct layers to ensure testability and maintainability. The dependency flow is strictly bottom-up.

MusicCore (Foundation)
├── pitch, interval, ChordQuality, Catalog, Instrument
└── (No dependencies)

DetectorKit (External Dependency)
├── Pitch detection algorithms (YIN / Peak picking)
└── (Written on Windows, tested on Mac)

PracticeModel (Business Logic)
├── Motif (Composition of protocols)
├── Routine, Slot
├── Evaluators (Detector, Choice, Self, Improv, No)
├── TimeBase (Metered, Clip, Free)
└── -> MusicCore

PracticeEngine (Runtime)
├── RoutineRunner
├── Transport (Clock, Metronome)
├── Evaluators (Adaptered)
├── Interfaces (PitchDetecting, MediaLibrary, AudioRoute)
└── -> PracticeModel

PracticeStore (Persistence)
├── RunRecord, AttemptRecord
├── History Management
└── -> PracticeModel

DetectorAdapter (Bridge)
├── Wraps DetectorKit for PracticeModel interfaces
└── -> DetectorKit, PracticeModel

PracticeSession (Integration)
├── SessionDriver (Time Line, Sound Output, Mic Input)
├── RecordBuilder
├── SampleRoutines (Hardcoded Data)
└── -> PracticeEngine, PracticeStore, DetectorAdapter

TrainerApp (UI & Control)
├── AudioEngine (AVAudioEngine, Synth, Input)
├── ViewModels
├── Views (SwiftUI List, NavigationStack)
└── -> PracticeSession
Dependency Rules
Logic vs. UI: Logic (PracticeEngine, Model) is separated from UI (TrainerApp). PracticeEngine does not import SwiftUI.
Testing: PracticeModel and PracticeEngine run unit tests with synthetic signals (Mac only). TrainerApp has no unit tests.
Hardware: Audio Input/Output is confined to the TrainerApp layer.
3. Runtime Architecture (The Practice Loop)
The application drives the practice loop on a Unified Time Line (Audio Host Time), not thread-based timers. This ensures accurate timing grading independent of OS jitter.

Execution Flow
Initialization: TrainerApp loads the PracticeSession.
Audio Engine: A single AVAudioEngine instance handles both Playback (clicks, prompts, backing) and Recording (Mic).
Driver: The SessionDriver chains segments on the time line. It acts as the bridge between the audio hardware and the logic engine.
Outputs: Schedules sounds for specific times (
T
+
Delay
T+Delay).
Inputs: Queries the Mic for notes within active windows (
T
−
Guard
T−Guard to 
T
+
Window
T+Window).
Engine: The RoutineRunner consumes events (notes, taps) and drives the Motif logic (checking progressions, end conditions).
Storage: Once the run reaches finished or is quit, RecordBuilder converts events into a RunRecord and saves to history.json.
Time Line Synchronization
Host Time: Driven by the audio engine's transport.
Delay Compensation: App reports iOS Output Delay and Input Delay. The runner shifts target times by the Output Delay and captures input by subtracting Input Delay.
Visual Click: Visible only on the Practice Screen. (Haptics are deferred to avoid mic interference).
4. Core Components
4.1. The Motif System (Composition-Based)
Motifs are not classes; they are data structures containing five interchangeable protocol parts. This allows adding new practice types without breaking existing ones.

Prompt: MicResponse (Play tone), TapResponse (Quiz buttons), NoResponse (Silent).
Response: Performance (Notes, Choice, None).
Evaluator: Returns AttemptResult (Pass/Fail, Score, Metrics).
DetectorEvaluator: Grades pitch/timing from Mic (Monophonic).
ChoiceEvaluator: Grades Tap Quiz input.
SelfEvaluator: Grades against user input zones (Good/Again).
Progression: How tempo or steps change (Fixed, Ramp, Schedule).
EndCondition: When the motif stops (LapCount, Duration).
4.2. Pitch Detection
Two detectors run in parallel on the raw mic signal.

Fast Detector (Monophonic): Time-domain (YIN). Used for the MVP. Reports one pitch.
Slow Detector (Polyphonic): Frequency-domain (Peak picking + Harmonic check). Used as a Probe.
Decision: Polyphonic results inform future decisions but do not fail the current slice (MVP).
Weakness: Cannot distinguish E2 from E2+E3 reliably.
4.3. Scoring System
Medals are removed from the MVP. A numerical Score is calculated per attempt.

Parts: Pitch (cents), Timing (ms), Speed (ms), Duration, Dynamics.
Aggregation: Parts are summed. Pass/Fail is determined by thresholds (e.g., ±25 cents).
Extra Notes: Penalized (e.g., -E points).
5. Key Decisions & Non-Goals
UI Implementation
Current: List View (Basic SwiftUI NavigationStack).
Deferred: Circular Loop View (Speculative in Design Doc).
Rationale: The circular view requires complex state management that does not pay off for the MVP's primary goal (proving live detection).
Audio Input
Mic Rule: The mic opens only when no app audio reaches the speaker.
Conflict: Prevents bleed of audible click/prompts into the mic.
Solution: Users must wear headphones for live grading, or the app skips grading for that motif.
Data Storage
Format: history.json in Application Support.
Erasability: The app does not delete the history file. The user must delete the file manually or start a "New History".
Routine Content
MVP: Three Sample Routines (Fretboard/Ear, Time/Technique, Song Work).
Data: Hardcoded seed data. No Builder UI exists yet.
6. Risks & Open Questions
Latency: If the combined Input Delay + Detection Time exceeds ~40-50ms, timing grades become unusable for fast playing. (Solved by GradeDelayMs logic in Plan 4A).
Polyphonic Reliability: Will the Slow Detector reliably identify chords for the ChordEvaluator? (Result pending Slice 1 Probe).
Audio Engine Conflict: Ensuring AVAudioEngine audio does not bleed into the mic during recording. (Solved by Mic Rule + Headphone switch).
YouTube Support: Current Plan 4A is No YouTube. Requires later architecture slice for MediaLibrary expansion.
7. Development Workflow
Writing: Code is written on Windows (No Swift toolchain).
Testing: Logic runs on Mac (Xcode).
Transfer: Git to Mac owner.
Gate: build.sh on Mac runs unit tests and build logs. Owner reviews logs on Windows to correct code.
Phone Gate: Product owner runs sample routines on iPhone with guitar to validate feel.
This document synthesizes the constraints and decisions from 2026-11-19-music-trainer-design.md, 2026-12-22-motif-architecture-design.md, 2026-11-30-slice-1-detection-probe.md, and 2026-12-22-plan-4a-practice-loop-design.md into the current architectural state.