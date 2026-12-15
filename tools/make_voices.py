#!/usr/bin/env python3
"""Make the voice clips the game plays (greetings, opening lines, clue lines, street calls).

    pip install edge-tts
    python tools/make_voices.py --dry-run     # list what would be made, no network
    python tools/make_voices.py               # make any clip that is missing
    python tools/make_voices.py --all         # also voice the non-clue background lines

Clips go to game/assets/audio/voices/<key>.mp3, where <key> is the first 10 hex characters of
the MD5 of the exact line (the game looks lines up the same way, so a clip is used only while
its text is unchanged). Missing clips are fine: the game falls back to silent text with small
speech blips. A manifest (voices_manifest.json) lists every clip with who says it.

Engines
  kokoro (default): offline, open licence (Apache 2.0), runs on CPU. Needs two files in tools/models/
    (not committed): kokoro-v1.0.int8.onnx and voices-v1.0.bin, from
    https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0
    pip install kokoro-onnx soundfile numpy ; ffmpeg must be on PATH.
  edge: Microsoft online voices via edge-tts (see the note on terms below).

Voice (edge engine): Indian-English neural voices (a woman's or a man's depending on the citizen), each
citizen nudged in pitch and speed so they do not all sound alike. Street calls (barks) are
louder, faster and higher, because vendors shout.

NOTE on terms: edge-tts uses Microsoft's online voices through an unofficial route. That is
fine to try and share inside the team, but for the final submission use the official
Azure AI Speech free tier (same voices) or record your own voices, and say which in
docs/audio.md. Generated clips are then plain files and the game works fully offline.
"""
import argparse
import asyncio
import hashlib
import json
import re
import sys
from pathlib import Path

import subprocess

ROOT = Path(__file__).resolve().parent.parent
MODELS = ROOT / "tools" / "models"
KOKORO_FEMALE = ["hf_alpha", "hf_beta"]     # Hindi-trained voices reading English: closest to an Indian accent in this model
KOKORO_MALE = ["hm_omega", "hm_psi"]
OUT = ROOT / "game" / "assets" / "audio" / "voices"
FEMALE = "en-IN-NeerjaNeural"
MALE = "en-IN-PrabhatNeural"


def key(text):
    return hashlib.md5(text.encode("utf-8")).hexdigest()[:10]


def female_ids():
    src = (ROOT / "game" / "scripts" / "world" / "layouts.gd").read_text(encoding="utf-8")
    return {m.group(1) for m in re.finditer(r'^\t"(\w+)": \{.*"female": true', src, re.M)}


def collect(everything):
    """{key: (text, npc_id, kind)} for every line worth voicing."""
    items = {}
    for f in sorted((ROOT / "content" / "levels").glob("*.json")):
        level = json.loads(f.read_text(encoding="utf-8"))
        for npc in level["npcs"]:
            def add(text, kind):
                items.setdefault(key(text), (text, npc["id"], kind))
            for t in npc.get("barks", []):
                add(t, "bark")
            for t in npc.get("greetings", []):
                add(t, "greeting")
            for t in npc.get("scripted_lines", []):
                add(t, "line")
            for r in npc.get("clue_reactions", []):
                add(r["says"], "reaction")
            for s in npc["knowledge_shards"]:
                if s.get("reveals_clue") or everything:
                    add(s["text"], "clue" if s.get("reveals_clue") else "colour")
    return items


def style(npc_id, kind, female):
    h = int(hashlib.md5(npc_id.encode()).hexdigest(), 16)
    pitch = (h % 9 - 4) * 3          # -12 .. +12 Hz
    rate = (h // 9 % 7 - 3) * 3      # -9 .. +9 %
    volume = 0
    if kind == "bark":               # shouting across a market
        pitch += 14 if female else 10
        rate += 12
        volume = 40
    return f"{rate:+d}%", f"{pitch:+d}Hz", f"{volume:+d}%"


async def make(items, females, limit):
    import edge_tts
    sem = asyncio.Semaphore(limit)

    async def one(k, text, npc_id, kind):
        path = OUT / f"{k}.mp3"
        if path.exists():
            return 0
        female = npc_id in females
        rate, pitch, volume = style(npc_id, kind, female)
        async with sem:
            try:
                await edge_tts.Communicate(text, FEMALE if female else MALE, rate=rate, pitch=pitch, volume=volume).save(str(path))
                return 1
            except Exception as e:   # one failure should not stop the rest
                print(f"  failed {k} ({npc_id}): {e}")
                return 0
    done = await asyncio.gather(*(one(k, *v) for k, v in items.items()))
    return sum(done)


def make_kokoro(items, females, shard, shards):
    import numpy as np
    from kokoro_onnx import Kokoro
    engine = Kokoro(str(MODELS / "kokoro-v1.0.int8.onnx"), str(MODELS / "voices-v1.0.bin"))
    made = 0
    todo = [(k, v) for i, (k, v) in enumerate(sorted(items.items())) if i % shards == shard]
    for n, (k, (text, npc_id, kind)) in enumerate(todo, 1):
        path = OUT / f"{k}.mp3"
        if path.exists() and path.stat().st_size > 1000:
            continue
        h = int(hashlib.md5(npc_id.encode()).hexdigest(), 16)
        pool = KOKORO_FEMALE if npc_id in females else KOKORO_MALE
        voice = pool[h % len(pool)]
        speed = 0.92 + (h // 7 % 6) * 0.025          # 0.92 .. 1.045, a little different for each citizen
        if kind == "bark":
            speed += 0.12                              # calling out is quicker
        audio, sr = engine.create(text, voice=voice, speed=speed, lang="en-us")
        audio = np.asarray(audio, dtype=np.float32)
        loud = np.abs(audio) > 0.01                    # trim silence at both ends
        if loud.any():
            idx = np.where(loud)[0]
            audio = audio[max(0, idx[0] - 800): idx[-1] + 1600]
        peak = float(np.abs(audio).max()) or 1.0
        audio = audio / peak * (0.97 if kind == "bark" else 0.8)   # street calls are louder than chat
        pcm = (np.clip(audio, -1, 1) * 32767).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(sr), "-ac", "1", "-i", "pipe:",
                        "-codec:a", "libmp3lame", "-b:a", "48k", str(path)], input=pcm, check=True)
        made += 1
        if made % 10 == 0:
            print(f"  shard {shard}: {made} made ({n}/{len(todo)})", flush=True)
    return made


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--all", action="store_true", help="also voice non-clue background lines")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--parallel", type=int, default=4)
    ap.add_argument("--engine", choices=["kokoro", "edge"], default="kokoro")
    ap.add_argument("--shard", type=int, default=0, help="with --shards N: only make every Nth clip (run N copies in parallel)")
    ap.add_argument("--shards", type=int, default=1)
    a = ap.parse_args()
    items = collect(a.all)
    females = female_ids()
    kinds = {}
    for _, _, kd in items.values():
        kinds[kd] = kinds.get(kd, 0) + 1
    chars = sum(len(t) for t, _, _ in items.values())
    print(f"{len(items)} lines, {chars} characters:", kinds)
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = {k: {"text": t, "npc": n, "kind": kd} for k, (t, n, kd) in items.items()}
    (OUT / "voices_manifest.json").write_text(json.dumps(manifest, indent=1, ensure_ascii=False), encoding="utf-8")
    if a.dry_run:
        return 0
    if a.engine == "kokoro":
        made = make_kokoro(items, females, a.shard, a.shards)
        print(f"made {made} new clips in {OUT}")
        return 0
    try:
        import edge_tts  # noqa: F401
    except ImportError:
        print("Install it first:  pip install edge-tts")
        return 1
    made = asyncio.run(make(items, females, a.parallel))
    print(f"made {made} new clips in {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
