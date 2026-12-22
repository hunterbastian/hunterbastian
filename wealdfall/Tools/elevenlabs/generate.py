#!/usr/bin/env python3
"""Turns sounds.json into mp3 files for Wealdfall, using the ElevenLabs API.

    python3 generate.py --list                  what exists and what is missing
    python3 generate.py --dry-run               what would be made, and how much of it; never touches the network
    python3 generate.py --kind effects          make every missing effect
    python3 generate.py --only roar_vharn,ui    just these
    python3 generate.py --only ui --force       make it again

The key is read from the ELEVENLABS_API_KEY environment variable and goes nowhere but the request header.
Python 3.8 or later, standard library only.
"""
import argparse
import http.client
import json
import os
import random
import re
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

API = "https://api.elevenlabs.io"
HERE = Path(__file__).resolve().parent
MANIFEST = HERE / "sounds.json"
OUT = HERE.parent.parent / "Assets" / "Wealdfall" / "Resources" / "Audio"
KINDS = ("effects", "music", "voices")
PLACEHOLDER = "FILL_ME_IN"
SFX_CREDITS_PER_SECOND = 40  # ElevenLabs' sound-effects docs, December 2026; an estimate, not a quote
RETRY = {429, 500, 502, 503, 504, 529}
ATTEMPTS = 6


class Fatal(Exception):
    """Nothing further can work: stop."""


class Failed(Exception):
    """This one file could not be made: carry on with the rest."""


class Job:
    def __init__(self, kind, ident, name, path, query, body, chars, seconds, role=None):
        self.kind, self.ident, self.name, self.path = kind, ident, name, path
        self.query, self.body, self.chars, self.seconds, self.role = query, body, chars, seconds, role

    @property
    def file(self):
        return OUT / (self.name + ".mp3")


# ---------------------------------------------------------------- manifest

def load():
    """Reads and checks the manifest, so mistakes cost nothing."""
    def once(pairs):
        seen = {}
        for key, value in pairs:
            if key in seen:
                raise Fatal(f"sounds.json: '{key}' appears twice")
            seen[key] = value
        return seen

    try:
        data = json.loads(MANIFEST.read_text(encoding="utf-8"), object_pairs_hook=once)
    except (OSError, ValueError) as error:
        raise Fatal(f"cannot read {MANIFEST}: {error}")

    jobs, faults = [], []

    def expect(ok, message):
        if not ok:
            faults.append(message)

    def number(value, low, high):
        return isinstance(value, (int, float)) and not isinstance(value, bool) and low <= value <= high

    models, formats = data["models"], data["output_formats"]
    for kind in KINDS:
        expect(str(formats[kind]).startswith("mp3_"), f"output_formats.{kind}: this script only writes mp3")

    for ident, fx in data["effects"].items():
        count = fx.get("variants", 1)
        expect(isinstance(count, int) and 1 <= count <= 8, f"{ident}: variants must be 1 to 8")
        expect(number(fx.get("duration_seconds"), .5, 30), f"{ident}: duration_seconds must be 0.5 to 30")
        expect(number(fx.get("prompt_influence"), 0, 1), f"{ident}: prompt_influence must be 0 to 1")
        expect(0 < len(fx.get("text", "")) <= 450, f"{ident}: text must be 1 to 450 characters")
        if faults:
            continue
        body = {"text": fx["text"], "duration_seconds": fx["duration_seconds"],
                "prompt_influence": fx["prompt_influence"], "model_id": models["effects"]}
        if fx.get("loop"):
            body["loop"] = True
        for i in range(1, count + 1):
            name = ident if count == 1 else f"{ident}_{i}"
            jobs.append(Job("effects", ident, name, "/v1/sound-generation", {"output_format": formats["effects"]},
                            body, len(fx["text"]), fx["duration_seconds"]))

    for ident, track in data["music"].items():
        expect(number(track.get("music_length_ms"), 3000, 600000), f"{ident}: music_length_ms must be 3000 to 600000")
        expect(0 < len(track.get("prompt", "")) <= 4100, f"{ident}: prompt must be 1 to 4100 characters")
        if faults:
            continue
        body = {"prompt": track["prompt"], "music_length_ms": track["music_length_ms"],
                "model_id": models["music"], "force_instrumental": True}
        jobs.append(Job("music", ident, ident, "/v1/music", {"output_format": formats["music"]}, body,
                        len(track["prompt"]), track["music_length_ms"] / 1000))

    roles = data["voices"]["roles"]
    for ident, line in data["voices"]["lines"].items():
        expect(line.get("role") in roles, f"{ident}: unknown role '{line.get('role')}'")
        expect(0 < len(line.get("text", "")) <= 1000, f"{ident}: text must be 1 to 1000 characters")
        if faults:
            continue
        role = roles[line["role"]]
        body = {"text": line["text"], "model_id": models["voices"], "voice_settings": role["settings"]}
        voice = urllib.parse.quote(str(role.get("voice_id", "")).strip(), safe="")
        jobs.append(Job("voices", ident, ident, f"/v1/text-to-speech/{voice}", {"output_format": formats["voices"]},
                        body, len(line["text"]), 0, line["role"]))

    names = set()
    for job in jobs:
        expect(re.fullmatch(r"[a-z0-9_]+", job.name), f"{job.name}: ids are lower-case letters, digits and _")
        expect(job.name not in names, f"{job.name}: two entries would write the same file")
        names.add(job.name)
    if faults:
        raise Fatal("sounds.json needs fixing:\n  " + "\n  ".join(faults))
    return data, jobs


def uncast(data, jobs):
    """Roles these jobs need that nobody has chosen a voice for."""
    roles = data["voices"]["roles"]
    needed = sorted({job.role for job in jobs if job.role})
    return [r for r in needed if str(roles[r].get("voice_id", "")).strip() in ("", PLACEHOLDER)]


# ---------------------------------------------------------------- network

class StayPut(urllib.request.HTTPRedirectHandler):
    """Never follow a redirect: it would carry the key to wherever it pointed."""
    def redirect_request(self, *args, **kwargs):
        return None


OPENER = urllib.request.build_opener(StayPut)


def read_key():
    key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if not key:
        raise Fatal("ELEVENLABS_API_KEY is not set. See README.md, step 1.")
    if not re.fullmatch(r"[\x21-\x7e]+", key):  # http.client would quote a malformed header value in its error
        raise Fatal("ELEVENLABS_API_KEY contains spaces or unprintable characters. Copy it again.")
    return key


def explain(error, key):
    """The server's own words, shortened, with the key struck out in case it was echoed."""
    try:
        raw = error.read(4000).decode("utf-8", "replace")
    except (OSError, http.client.HTTPException):
        raw = ""
    try:
        detail = json.loads(raw).get("detail", raw)
        if isinstance(detail, dict):
            detail = " / ".join(str(detail[k]) for k in ("code", "status", "message") if detail.get(k)) or json.dumps(detail)
        elif not isinstance(detail, str):
            detail = json.dumps(detail)
    except (ValueError, AttributeError):
        detail = raw
    return " ".join(detail.split()).replace(key, "[key]")[:300] or "no details given"


def fetch(job, key):
    request = urllib.request.Request(
        API + job.path + "?" + urllib.parse.urlencode(job.query),
        data=json.dumps(job.body).encode("utf-8"), method="POST",
        headers={"xi-api-key": key, "Content-Type": "application/json", "Accept": "audio/mpeg"})
    for attempt in range(1, ATTEMPTS + 1):
        try:
            with OPENER.open(request, timeout=600) as reply:
                kind = reply.headers.get("Content-Type", "")
                audio = reply.read()
            if len(audio) < 500 or not (audio[:3] == b"ID3" or (audio[0] == 0xFF and audio[1] & 0xE0 == 0xE0)):
                raise Failed(f"the reply was not an mp3 ({kind or 'no type'}, {len(audio)} bytes)")
            return audio
        except urllib.error.HTTPError as error:
            code, why = error.code, explain(error, key)
            if code == 401:
                raise Fatal(f"401, the key was refused. Check ELEVENLABS_API_KEY and that the key is allowed to use "
                            f"this feature.\n  ElevenLabs says: {why}")
            if code == 402:
                raise Fatal(f"402, out of credits or not included in this plan.\n  ElevenLabs says: {why}")
            if code == 403:
                raise Fatal(f"403, this plan or key may not use this feature or model.\n  ElevenLabs says: {why}")
            if code == 404 and job.role:
                raise Failed(f"404, no such voice for role '{job.role}'? {why}")
            if code not in RETRY:
                raise Failed(f"{code}: {why}")
            if attempt == ATTEMPTS:
                raise Failed(f"gave up after {ATTEMPTS} tries, last answer {code}: {why}")
            wait = min(60, 2 ** attempt) * random.uniform(.8, 1.2)
            asked = error.headers.get("Retry-After", "") if error.headers else ""
            if asked.isdigit():
                wait = max(wait, min(int(asked), 300))
            print(f"    {code}, trying again in {wait:.0f}s", flush=True)
            time.sleep(wait)
        except (urllib.error.URLError, http.client.HTTPException, OSError) as error:
            # Not retried: the sound may already have been made and charged for.
            reason = str(getattr(error, "reason", error)).replace(key, "[key]")
            raise Failed(f"connection trouble ({reason}). It may still have been charged; check your usage before rerunning")


def save(path, audio):
    """Writes beside the target and swaps it in, so an interrupted run never leaves half a file."""
    path.parent.mkdir(parents=True, exist_ok=True)
    handle, temporary = tempfile.mkstemp(dir=path.parent, prefix="." + path.stem, suffix=".tmp")
    try:
        with os.fdopen(handle, "wb") as out:
            out.write(audio)
        os.chmod(temporary, 0o644)
        os.replace(temporary, path)
    except BaseException:
        os.unlink(temporary)
        raise


# ---------------------------------------------------------------- commands

def amount(job):
    return f"{job.chars:>5} chars" if job.kind == "voices" else f"{job.seconds:>7.1f} s  "


def show(jobs):
    for job in jobs:
        print(f"  {'have   ' if job.file.exists() else 'missing'}  {job.kind:<8} {amount(job)}  {job.name}")
    print(f"{sum(j.file.exists() for j in jobs)} of {len(jobs)} files exist in {OUT}")


def totals(jobs):
    print("Would make:" if jobs else "Nothing to make.")
    for kind in KINDS:
        mine = [j for j in jobs if j.kind == kind]
        if not mine:
            continue
        if kind == "voices":
            print(f"  voices   {len(mine):>3} files, {sum(j.chars for j in mine)} characters")
        else:
            seconds = sum(j.seconds for j in mine)
            guess = f", very roughly {seconds * SFX_CREDITS_PER_SECOND:,.0f} credits" if kind == "effects" else ""
            print(f"  {kind:<8} {len(mine):>3} files, {seconds:.1f} seconds{guess}")
    if jobs:
        print("Check current rates at https://elevenlabs.io/pricing before you run it for real.")


def run(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--list", action="store_true", help="show every file and whether it exists")
    parser.add_argument("--dry-run", action="store_true", help="show what would be made; no key or network needed")
    parser.add_argument("--only", metavar="ID,ID", help="just these ids (or one take, such as step_wood_2)")
    parser.add_argument("--kind", choices=KINDS, help="just this kind")
    parser.add_argument("--force", action="store_true", help="make files again even if they exist (costs credits)")
    args = parser.parse_args(argv)

    data, jobs = load()
    if args.kind:
        jobs = [j for j in jobs if j.kind == args.kind]
    if args.only is not None:
        wanted = {w.strip() for w in args.only.split(",") if w.strip()}
        unknown = sorted(wanted - {j.ident for j in jobs} - {j.name for j in jobs})
        if unknown or not wanted:
            raise Fatal("no such id" + (f" among {args.kind}" if args.kind else "") + ": " + (", ".join(unknown) or "(none given)"))
        jobs = [j for j in jobs if j.ident in wanted or j.name in wanted]

    if args.list:
        show(jobs)
        return 0

    todo = [j for j in jobs if args.force or not j.file.exists()]
    missing = uncast(data, todo)
    if args.dry_run:
        for job in todo:
            print(f"  {job.kind:<8} {amount(job)}  {job.name}.mp3{'  (replaces the existing file)' if job.file.exists() else ''}")
        if len(jobs) > len(todo):
            print(f"  {len(jobs) - len(todo)} already there, skipped")
        totals(todo)
        if missing:
            print("Still needs a voice_id in sounds.json: " + ", ".join(missing))
        return 0

    if not todo:
        print("Everything is already there. Use --force to make it again.")
        return 0
    if missing:
        raise Fatal("no voice chosen for: " + ", ".join(missing) + ".\n  Put each voice_id in sounds.json (README.md, step 3), "
                    "or leave voices out with --kind effects or --kind music.")
    key = read_key()

    failures = []
    for i, job in enumerate(todo, 1):
        print(f"[{i}/{len(todo)}] {job.name}", flush=True)
        try:
            save(job.file, fetch(job, key))
        except Failed as error:
            failures.append(job.name)
            print(f"    failed: {error}", flush=True)
    print(f"{len(todo) - len(failures)} made in {OUT}")
    if failures:
        print("Failed: " + ", ".join(failures) + "\nRun the same command again to retry only those.")
    return 1 if failures else 0


if __name__ == "__main__":
    try:
        sys.exit(run())
    except Fatal as error:
        sys.exit(f"error: {error}")
    except KeyboardInterrupt:
        sys.exit("\nstopped; finished files are kept, run again to continue")
