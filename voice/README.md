# Read-aloud clips (chiShona, isiNdebele)

Android's text-to-speech engines have no chiShona or isiNdebele voice, so
"Read aloud" on a result plays short recorded clips instead. English uses
the phone's own engine.

A result is read as a sequence of fixed phrases, so 35 clips per language
cover every possible result. For example:

    voice_likely  label_maize_rust  voice_band_high  voice_guide
    "The most likely problem is:" "Maize rust" "CropShield is very sure." "This is a guide, not a lab test."

## Recording

1. Fill in the `chishona` / `isindebele` columns of `clips_to_record.csv`.
   Have the agronomist check the disease names and the safety sentences
   (`voice_viral`, `voice_see_officer`) before recording.
2. Record each line as its own file, named after `clip_id`:
   `assets/voice/sn/voice_likely.m4a`, `assets/voice/nd/label_maize_rust.m4a`, ...
   - `.m4a` (AAC), mono, 64 kbps, 44.1 kHz. `.mp3` and `.ogg` also work.
   - Quiet room, phone or USB mic 20-30 cm away, the same speaker for every
     clip of a language, about 0.2 s of silence at each end, no music.
   - Speak slowly and plainly: listeners may be outdoors.
3. Run `flutter test test/voice_test.dart`. It lists any clip a language is
   still missing.

Clips are used only when a language has the complete set. Until then that
language falls back to English text-to-speech, and the app says so. 35 clips
are roughly 0.5 MB per language.

The advice text ("What to do now") is free text, so it is not recorded. It
is read aloud only where the phone has a voice for the app language.

If `labels.txt` or the phrases change, regenerate the CSV: the `clip_id`
column must equal `allClipIds()` in `lib/core/speech_script.dart`, and
`test/voice_test.dart` checks that.
