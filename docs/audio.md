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
| Dialogue voice | the line is spoken; the text types at the speed of the voice | clips from `tools/make_voices.py` (already in the repo) |
| Street calls and mutters | each citizen calls out a trade cry or a short symptom they already describe ("two for ten, two for ten!"), heard only when near them | clips from `tools/make_voices.py` (already in the repo) |
| Ducking | the surroundings drop by 9 dB while a conversation is open | `Ambient` audio bus |

Voice clips are looked up by the exact text of the line (MD5 key), so editing a line means
re-running the tool for that line; an old clip is simply never used.

## The voice clips

All 254 clips are already made and committed in `game/assets/audio/voices/` (about 6.7 MB, 17 minutes of speech):
greetings, opening lines, clue lines, cross-examination replies and the street calls. They were made offline
with **Kokoro** (an open text-to-speech model, Apache 2.0 licence), so there is no online service and no
licence problem. `voices_manifest.json` in that folder says which line each file is and who says it.

- Two women's and two men's voices, shared out between the citizens, each with a slightly different speed.
  Street calls are faster and louder.
- They read English with Hindi-trained voices, which is the closest accent this model has. **Nobody has listened to them yet**
  (the author had no audio device). If a voice sounds wrong, change `KOKORO_FEMALE` / `KOKORO_MALE` at the top of
  `tools/make_voices.py` and delete the clips you want redone.
- Open the project in Godot once so it imports the new `.mp3` files before exporting. Until it does, the game
  just plays without voices.

To remake or add clips (only missing ones are made):

```
pip install kokoro-onnx soundfile numpy      # ffmpeg must be on PATH
# put kokoro-v1.0.int8.onnx and voices-v1.0.bin in tools/models/ (from the kokoro-onnx releases page)
python tools/make_voices.py --shard 0 --shards 2 &  python tools/make_voices.py --shard 1 --shards 2
```

A clip is looked up by the exact text of the line (MD5 key). If you edit a line, remake it; the old clip is never used.

Real recorded voices sound the most natural. To swap one in, record it, save it as `<key>.mp3`
(the key is in the manifest) and replace the file. Get permission from anyone you record.

(`--engine edge` still works for Microsoft's online voices, but that route is unofficial; do not use it for the submission.)

## Not done yet

- A bus conductor calling "ticket, ticket": there is no bus citizen in the current levels. When a bus level exists,
  give its driver or conductor `barks` and the same system voices it.
- Nothing here has been listened to on the demo laptop. Check volume balance there.
- Replies written live by the AI model have no recorded voice (they cannot, since they do not exist beforehand). They
  use the speech blips instead.


## Citizen voices are switched off
The generated citizen voices sounded too obviously synthetic, so `Sfx.CITIZEN_VOICES` is `false`: the dialogue card shows text with the typing blips only, and citizens no longer call out in the street. The clips stay in `assets/audio/voices/`; set the constant to `true` to bring them back. Rain, footsteps, the auto stand radio and the other ambience are unchanged.
