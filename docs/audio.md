# Sound and voice

Everything here works with **no audio files at all** (the game just plays the code-made sounds
and shows text). Voice clips are an optional layer that switches on by itself when the files exist.

## What plays, and where it comes from

| Sound | How it works | Source |
| --- | --- | --- |
| Rain | Three layers (soft drizzle, steady rain, heavy downpour) crossfade by one `rain level`. Rain fades in over 12 s or more as a gentle drizzle; the KR Market flood event then swells it into heavy rain over about 22 s. A far-off rumble plays once, only after the rain is already heavy. | made by code in `autoload/sfx.gd` |
| Awnings, market murmur, horns | placed in the street, loud near, quieter and a little muffled far away | made by code |
| Footsteps | soft; tap on pavement, scuff on road, splash when wet | made by code |
| Auto stand radio | a short original tune, played thin like an old speaker, only within about 16 m of the auto driver | made by code (original, no film song) |
| Citizen speech blips | tiny pitched bleeps per letter while a line types; each citizen has their own pitch | made by code |
| Dialogue voice | the line is spoken; the text types at the speed of the voice | clips from `tools/make_voices.py` |
| Street calls and mutters | each citizen calls out a trade cry or a short symptom they already describe ("two for ten, two for ten!"), heard only when near them | clips from `tools/make_voices.py` |
| Ducking | the surroundings drop by 9 dB while a conversation is open | `Ambient` audio bus |

Voice clips are looked up by the exact text of the line (MD5 key), so editing a line means
re-running the tool for that line; an old clip is simply never used.

## Making the voice clips

```
pip install edge-tts
python tools/make_voices.py --dry-run     # count first
python tools/make_voices.py               # about 250 clips, roughly 7 MB
```

Then open the project once in Godot (or run the build) so it imports the new files, and commit
`game/assets/audio/voices/`.

**Licence note, decide before submitting.** `edge-tts` reaches Microsoft's online voices through an unofficial
route. Use it for trying things out. For the submitted game, either make the same clips with the
official Azure AI Speech free tier, or record real voices. Recording your own voices (teammates shouting
"two for ten, two for ten!") also sounds the most real, as long as the people recorded agree. Name each clip by its
MD5 key (the manifest in the voices folder shows which line each key is) and drop it in as `<key>.mp3`.

## Not done yet

- A bus conductor calling "ticket, ticket": there is no bus citizen in the current levels. When a bus level exists,
  give its driver or conductor `barks` and the same system voices it.
- Nothing here has been listened to on the demo laptop. Check volume balance there.
- Replies written live by the AI model have no recorded voice (they cannot, since they do not exist beforehand). They
  use the speech blips instead.
