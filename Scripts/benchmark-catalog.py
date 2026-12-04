#!/usr/bin/env python3
"""Metadata-only catalog audit. Never writes retrieved lyric text to disk.
Run with --live to query LRCLIB; without it, create a pending benchmark sheet.
Availability and timestamp structure do not establish vocal alignment.
"""
import argparse
import csv
import datetime
import json
import re
import subprocess
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

TRACKS = [
    ("Someone Like You", "Adele", "sparse vocals"),
    ("Hello", "Adele", "long held notes"),
    ("Blinding Lights", "The Weeknd", "repeated chorus"),
    ("bad guy", "Billie Eilish", "staccato"),
    ("Happier Than Ever", "Billie Eilish", "energy change"),
    ("Lose Yourself", "Eminem", "fast vocals"),
    ("Godzilla", "Eminem", "very fast vocals"),
    ("Bohemian Rhapsody", "Queen", "multiple sections"),
    ("Fix You", "Coldplay", "instrumental build"),
    ("Yellow", "Coldplay", "sustained phrases"),
    ("Dreams", "Fleetwood Mac", "steady phrasing"),
    ("Take Five", "The Dave Brubeck Quartet", "instrumental"),
    ("Time", "Hans Zimmer", "instrumental"),
    ("Tum Hi Ho", "Arijit Singh", "Hindi"),
    ("Channa Mereya", "Arijit Singh", "Hindi held notes"),
    ("Kesariya", "Arijit Singh", "Hindi repeated chorus"),
    ("Kun Faya Kun", "A.R. Rahman", "long devotional phrases"),
    ("Pasoori", "Ali Sethi", "Punjabi Urdu"),
    ("Afreen Afreen", "Rahat Fateh Ali Khan", "Urdu"),
    ("Enjoy Enjaami", "Dhee", "Tamil"),
    ("Despacito", "Luis Fonsi", "Spanish fast vocals"),
    ("Bailando", "Enrique Iglesias", "Spanish"),
    ("Dernière danse", "Indila", "French"),
    ("Alors on danse", "Stromae", "French repeated hook"),
    ("Garota de Ipanema", "Antônio Carlos Jobim", "Portuguese"),
    ("Dynamite", "BTS", "group vocals"),
    ("Spring Day", "BTS", "Korean"),
    ("夜に駆ける", "YOASOBI", "Japanese fast vocals"),
    ("Lemon", "米津玄師", "Japanese"),
    ("Tamally Maak", "Amr Diab", "Arabic"),
]

def normal(value):
    return " ".join(re.findall(r"\w+", unicodedata.normalize("NFKC", value).casefold()))

def summarize(rows, title, artist):
    candidates = [r for r in rows if normal(r.get("trackName", "")) == normal(title)
                  and normal(artist) in normal(r.get("artistName", ""))]
    if not candidates:
        return {"status": "unresolved_recording", "candidate_count": 0}
    metadata = []
    for row in candidates:
        lrc = row.get("syncedLyrics") or ""
        lines = [line for line in lrc.splitlines() if re.match(r"\[\d+:\d", line)]
        metadata.append({"recording_id": row.get("id"), "album": row.get("albumName"),
            "duration": row.get("duration"), "instrumental": row.get("instrumental", False),
            "timed_lines": len(lines), "word_sync_advertised": row.get("hasWordSync", False),
            "structured_lyrics_present": bool(row.get("lyricsfile"))})
    # Do not cherry-pick the recording with the best timing. Ambiguous editions
    # require a human to identify the matching album/duration before scoring.
    if len(candidates) != 1:
        return {"status": "ambiguous_recording", "candidate_count": len(candidates), "candidates": metadata}
    row = candidates[0]
    lrc = row.get("syncedLyrics") or ""
    lines = [line for line in lrc.splitlines() if re.match(r"\[\d+:\d", line)]
    inline = sum(bool(re.search(r"<\d+:\d", line)) for line in lines)
    return {"status": "instrumental" if row.get("instrumental") else "timed" if lines else "no_synced_lyrics",
            "candidate_count": 1, "recording_id": row.get("id"), "album": row.get("albumName"),
            "duration": row.get("duration"), "timed_lines": len(lines), "inline_timed_lines": inline,
            "candidates": metadata, "word_sync_advertised": row.get("hasWordSync", False),
            "timing_structure": "inline_present_requires_validation" if inline else "line_only" if lines else "none"}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--live", action="store_true")
    parser.add_argument("--output", default="artifacts/listening-benchmark")
    args = parser.parse_args()
    directory = Path(args.output); directory.mkdir(parents=True, exist_ok=True)
    results = []
    stop_requests = False
    for index, (title, artist, category) in enumerate(TRACKS, 1):
        result = {"id": index, "title": title, "artist": artist, "category": category,
                  "status": "not_run", "alignment": "not_measured", "listener_preference": "not_tested"}
        if args.live and stop_requests:
            result["status"] = "not_run_after_rate_limit"
        elif args.live:
            url = "https://lrclib.net/api/search?" + urllib.parse.urlencode({"track_name": title, "artist_name": artist})
            try:
                # The system curl uses macOS certificate trust. Do not disable
                # TLS verification to work around Python's missing CA bundle.
                response = subprocess.run(["/usr/bin/curl", "--fail", "--silent", "--show-error",
                    "--max-time", "15", "--max-filesize", "2000000", "--user-agent", "Lyricly-Benchmark/1.0", url],
                    capture_output=True, check=True, timeout=20)
                data = response.stdout
                if len(data) > 2_000_000:
                    raise ValueError("response_too_large")
                rows = json.loads(data)
                if not isinstance(rows, list):
                    raise ValueError("unexpected_response")
                result.update(summarize(rows, title, artist))
            except (urllib.error.URLError, ValueError, TimeoutError, subprocess.SubprocessError) as error:
                result["status"] = "request_failed"
                result["error_type"] = type(error).__name__
                if isinstance(error, subprocess.CalledProcessError):
                    if b"429" in (error.stderr or b""):
                        result["status"] = "rate_limited"
                        stop_requests = True
                    elif b"503" in (error.stderr or b""):
                        result["status"] = "service_busy"
                        stop_requests = True
            print(f"{index:02d}/30 {title}: {result['status']}", flush=True)
            time.sleep(0.35)
        results.append(result)
    report = {"generated_at": datetime.datetime.now(datetime.timezone.utc).isoformat(),
              "source": "LRCLIB", "live": args.live,
              "limitations": "Catalog metadata audit only. Recording matches require review. No vocal alignment or competitor preference measured.",
              "tracks": results}
    (directory / "catalog-audit.json").write_text(json.dumps(report, indent=2, ensure_ascii=False))
    fields = ["id", "title", "artist", "category", "status", "timing_structure", "alignment", "listener_preference"]
    with (directory / "listening-matrix.csv").open("w", newline="") as file:
        writer = csv.DictWriter(file, fieldnames=fields, extrasaction="ignore")
        writer.writeheader(); writer.writerows(results)

if __name__ == "__main__":
    main()
