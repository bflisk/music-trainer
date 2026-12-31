- I keep the basic UI for now, it just needs to be cleaned up to:
	1. Provide all information needed
	2. Not provide unneeded information
	3. Organize effectively elements that already exist
- I need to implement the builder into the application
- "Chord Changes" motif 
	- "Lap x of y" row only appears after lap 1 is complete. This row needs to exist the entire time.
	- Sound on the metronome only works for the first bar, then falls silent
	- The purpose of this motif isn't exactly understood by me.
- "Improvisation" motif
	- Has the same problem as the Chord Changes motif, where only the first bar of the metronome has sound and the rest don't

## **UI**
The first pass UI should use the default apple user interface style. Additional style may be needed for corner buttons that are detailed further down.

**Routines List View**
- a "+" icon must appear on the bottom left, which takes a user to the **New Routine View**.
- Different routines should have their own bounding boxes and not show in the same bounding box.
- If a user already has one or more saved routines, they should appear listed here as pills, with their titled. Clicking on a saved routine takes the user to the **Routine Detail View**

**New Routine View**
- Says "Create New Routine" on the top in title text
- User can provide text into fields
	- Title (mandatory)
	- Description (optional)
- "X" button on the bottom left which takes the user back to the **Routines List View**.
- "->" button takes the user to the **Edit Routine View**, only if the user has filled in all mandatory fields on this screen.

**Edit Routine View**
- Routine name is located at the top of the screen in title text
- "✓" button on bottom left, which takes a user back to the **Routines List View**.
- "+ Add Motif" button on bottom right of the screen that takes the user to the **Add Motif View**.
- Motifs that have been added to the routine should be listed in the exact same style as routines are listed on the **Routines List View**.

**Add Motif View**
- "Motifs" is located at the top of the screen in title text
- Motifs are listed in the same style as routines are listed in **Routines List View**. Only previously saved motifs are listed on this screen.
- "X" button on the bottom left of the screen, which takes the user back to the **Edit Routine View**
- "+ Create Motif" button on the bottom right of the screen takes the user to the **Motif Config View**, with no chosen values on the view. The steps 2 and 3 subsections will be greyed out until the user chooses a time base.
- Clicking on a saved motif in the motif list takes the user to the **Motif Config View**, with all values already filled out.

**Motif Config View**
- Motif title appears on the top of the view in title text. The text is editable. If the motif opened is a saved motif, then the motif name appears at the top. If the motif is a new motif, then the title should be "New Motif N", with N eliminating the possibility of name duplication by incrementing by 1 if "New Motif N" already exists.
- Motif configuration is split into three sections. Section names are in bold. Options marked with a "(x)" are not present in the first pass of the application and will be added later.:
- **Pick a Time Base**:
	- Free
		- Time base does not track time at all
	- Fixed
		- User chooses a target BPM and duration of motif. Motif stays at the target BPM the entire time.
	- Ramp
		- User chooses start BPM and target BPM, along with ramp size S in BPM and duration D of ramp in bars. The motif begins at the start BPM and increments by S every D bars. If the user fails via the evaluator, the ramp decrements by S BPM on the next bar and again waits D bars to increment again, barring another failure, which would decrement the user again by S BPM. The floor for decrement is the start BPM, and the ceiling is the target BPM.
	- Random
		- User chooses a floor F and ceiling C range for the BPM, step size S, duration D in bars, and count C. The app chooses at random within the range, starting at the floor and incrementing by S * x to choose the target BPM for the current iteration, where x is a random integer selected by the random selector, constrained by x = int((C - F) / S).
- If time base is Free or Fixed, the user should be able to edit the duration of the motif in minutes/seconds
- If time base is ramp or random, the user should specify the time duration in bars, with the app outputting the time it will take to complete the bars entered by taking (1/bpm) * bar_count * 4
- **Pick a Content**:
	- Note
		- User chooses time duration of note (Only applicable for Fixed, Ramp, and Random time bases). Options are:
			- whole
			- half
			- quarter
			- triplet
			- eighth
		- User chooses whether they are given a note name or note audio as the prompt
		- The option below should only appear for those options labelled with (y). User chooses the pool of notes by deselecting potential notes from the pool of 12. The app by default displays sharps, but there should be a toggle in this section to show flats. If the user toggles flats to appear, the motif will display note names as flats instead of sharps during practice.
		- User chooses how notes are generated. Option should be called "Generation Method":
			- (y) Random (default): Motif simply chooses notes from the pool chosen at random
			- (y) Sequential: An "Edit Sequence" button appears, which takes the user to a separate screen, allowing them to switch up the order of notes (only notes in the user-designated pool should appear here). In this mode, the motif shows the notes in the pool in the order designated, looped 
		- If time base is free, an option is revealed that allows the user to select how much time in seconds they have to play the correct note.
	- Chord 
		- User chooses time duration of chord (Only applicable for Fixed, Ramp, and Random time bases). Options are:  
			- whole  
			- half  
			- quarter  
			- triplet  
			- eighth
		- User chooses whether they are given a chord name or chord audio as the prompt
		- Below, this option should only appear for those options labelled with (y). User chooses the pool of chords by deselecting potential chords from the existing pool defined in this app. The app by default displays sharps, but there should be a toggle in this section to show flats for chord roots. If the user toggles flats to appear, the motif will display note names as flats instead of sharps during practice.  
		- User chooses how chords are generated. Option should be called "Generation Method":  
			- (y) Random (default): Motif simply chooses chords from the pool chosen at random 
			- (y) Sequential: An "Edit Sequence" button appears, which takes the user to a separate screen, allowing them to switch up the order of notes (only notes in the user-designated pool should appear here). In this mode, the motif shows the notes in the pool in the order designated, looped
		- If time base is free, an option is revealed that allows the user to select how much time in seconds they have to play the correct chord.
	- Tab (x)
	- Sheet Music (x)
	- Audio Clip
		- User can choose a file using a file selector or have the option to record a clip themselves
		- Once a clip is loaded, the user can edit the start and end of the clip.
		- User can edit how many time the clip is played in the motif
		- User can supply a bpm for the clip. If a bpm is supplied, the metronome plays over the clip.
	- Youtube Clip (x)
- **Pick Method of Evaluation**:
	- None
		- No evaluation is run on the motif and only completion is tracked and logged
	- Self
		- User provides input that determines correctness. The input depends on the content.
			- "Pass" and "Fail" buttons for the following content types:
				- Audio Clip
			- If Note content:
				- Buttons shown are the ones in the preconfigured pool from the user
			- If Chord content:
				- Buttons shows are the ones in the preconfigured pool from the user
	- Detector
		- The detector uses the audio detection algorithm already existing in the repo to detect whether the user played the correct note or chord, for the note and chord contents.
		- The detector is not available for the audio clip content type
		- If the detector comes to a verdict, pass or fail, it will wait 3 seconds before going to the next prompt, and it will tell the user what it detected during these 3 seconds, so that the user can see the difference between what the prompt was and what they played.

**Routine Detail View**
- The routine title at the top of the screen in title text
- The list of motif associated with the routine.
- A button that says "practice" below the list of motifs which takes the user to the **Routine Practice View**
- A button below practice called "edit" that takes the user to the **Edit Routine View**

**Routine Practice View**
- The routine practice view should just show the routine name at the top in title text
- Current motif name underneath the routine name in subtitle text
- Next motif name in smaller text underneath the current motif. If there is no next motif, nothing should be displayed
- A bpm should be displayed at the bottom middle of the screen
- The user should be able to exit the practice screen via a button with an "x" on it on the bottom left of the screen
- The user can also advance to the next motif via button on the bottom left with an ascii arrow icon on it.