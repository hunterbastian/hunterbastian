# Recorded audio for Wealdfall

The game is fully playable without this: `Synth.cs` makes every effect and two music tracks itself. This tool replaces
them with richer recordings from ElevenLabs, and adds the spoken lines, which have no synthetic version. You run it on
your own machine; the mp3 files it writes are what ships.

`sounds.json` holds every prompt and line. `generate.py` needs only Python 3.8 or later.

## Steps

1. **Get a key.** Use a paid ElevenLabs plan (see *Licence*). Create an API key in your account and put it in your
   shell for this session only. This prompts for it, so it stays out of your shell history:

   ```sh
   read -rs ELEVENLABS_API_KEY && export ELEVENLABS_API_KEY
   ```

2. **Look before you spend.** Neither command needs a key or the network:

   ```sh
   python3 generate.py --list
   python3 generate.py --dry-run
   ```

3. **Pick voices.** `sounds.json` has four roles under `voices.roles`, each with a `casting` note. Choose a voice for each
   in the ElevenLabs voice library, copy its voice ID, and replace `FILL_ME_IN`. Prefer voices made for the library or
   designed from a description. Do not clone a real person, or pick a sound-alike, without their written consent.

4. **Try a few, listen, then do the rest.**

   ```sh
   python3 generate.py --only roar_vharn,step_wood,fallen_1
   python3 generate.py --kind effects
   python3 generate.py --kind voices
   python3 generate.py --kind music        # read "Licence" first
   ```

5. **Open Unity.** Files land in `Assets/Wealdfall/Resources/Audio/` and are found by name; no code changes. Suggested
   import settings for iPhone:

   | Files | Load Type | Compression | Other |
   |---|---|---|---|
   | `music_*`, `wind_loop` | Compressed In Memory | Vorbis, about 50% | Load In Background |
   | voice lines | Compressed In Memory | Vorbis, about 60% | Force To Mono |
   | everything else | Decompress On Load | ADPCM | Force To Mono |

   Avoid Streaming for music: the game loops a recorded track by overlapping its end with its own beginning, and that
   has not been tested with streamed clips.

## Keeping the cost down

- Files that exist are skipped, so a rerun only makes what is missing. `--force` makes, and charges for, them again.
- To redo one bad take: `--only step_wood_2 --force`.
- Sounds with `variants` are made that many times (`step_wood_1`, `_2`, …). The game picks between them at random.
- `--dry-run` totals seconds and characters. Its credit figure covers effects only and uses the 40 credits per second in
  the sound-effects docs. Check [pricing](https://elevenlabs.io/pricing) for real numbers.
- 429 and 5xx replies are retried with a growing delay. Dropped connections are not, because you may have been charged.

## Licence

Not legal advice, and terms change. Read the linked pages yourself before you release anything.

- **Free plan: no commercial use**, and published work must credit ElevenLabs. Paid plans include a commercial licence,
  except for features marked beta.
  [Publishing generated content](https://elevenlabs.io/docs/help-center/legal/can-i-publish-the-content-i-generate-on-the-platform)
- **Music has its own, stricter rules, and games are singled out.** Self-serve paid plans exclude "Studio Games". The
  music terms describe an exempt "Indie Game" as one with under $500,000 lifetime revenue, from a developer or publisher
  with under $1,000,000 a year from games. You must check that you qualify, and you have 60 days to change plan if you
  stop qualifying. An older page defines Studio Games differently: any monetised game on more than one platform.
  **If Wealdfall will earn money, get a written answer from ElevenLabs before shipping generated music.** The built-in
  synthetic music has no such limits.
  [Music terms](https://elevenlabs.io/music-terms) ·
  [Model-specific terms](https://elevenlabs.io/eleven-music-model-specific-terms)
- Keep a note of your plan and the date you generated each batch.

## Never ship the key

Anything inside a game build can be extracted, including strings in IL2CPP binaries and requests made at run time. A
leaked key lets strangers spend your credits. So the game never calls ElevenLabs: only this script does. Do not put the key
in `sounds.json`, a Unity asset, a `.env` file in the project, or a commit. If it leaks, revoke it in your account at once.

## What was checked, and what was not

Checked in December 2026. ElevenLabs' site could not be opened directly from the machine this was written on, so endpoint
details come from the official Python SDK, version 2.85.0, which is generated from their API definition. Everything else
comes from search extracts of their pages. **No request has been sent to the real API.**

| | Source |
|---|---|
| `POST /v1/sound-generation`: `text`, `duration_seconds` 0.5 to 30, `prompt_influence` 0 to 1, `loop`, `model_id` | SDK, [reference](https://elevenlabs.io/docs/api-reference/text-to-sound-effects/convert) |
| `POST /v1/text-to-speech/{voice_id}`: `text`, `model_id`, `voice_settings` | SDK, [reference](https://elevenlabs.io/docs/api-reference/text-to-speech/convert) |
| `POST /v1/music`: `prompt`, `music_length_ms` 3000 to 600000, `force_instrumental`, `model_id` | SDK, [reference](https://elevenlabs.io/docs/api-reference/music/compose) |
| `output_format` in the query string, `xi-api-key` header | SDK |
| `eleven_text_to_sound_v3`, `music_v2_5`. The API's defaults are older models due for removal in early 2027, so the manifest names these | SDK, [models](https://elevenlabs.io/docs/overview/models) |
| `eleven_v4` for speech | [About v4](https://elevenlabs.io/docs/help-center/product/core-capabilities/text-to-speech/what-is-eleven-v4) |

Not confirmed:

- **Looping on the v3 effects model.** The models page says yes, an ElevenLabs blog post says only v2. It affects
  `wind_loop` alone, and the game crossfades recorded loops over themselves, so a poor seam is hidden either way.
- **Effect prompt length.** 450 characters is the limit given for the website; the API's own limit was not found. The
  manifest stays under 450.
- **Credit cost** of music, speech, and v3 effects specifically.
- **Whether v4 honours `style` or `speed`.** The docs mention only stability and similarity, so only those are sent.
- **Which plans permit music in an Indie Game.** The definitions were found; the full table of rights by plan was not.
