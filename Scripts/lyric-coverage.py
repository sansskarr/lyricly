"""Lyric coverage benchmark: real catalogue metadata (iTunes Search) -> LRCLIB, old matcher vs new."""
import json, re, sys, time, unicodedata, urllib.parse, urllib.request
UA = {"User-Agent": "LyricsCoverageCheck/0.1"}
OUT = sys.argv[1]
SONGS = """Blinding Lights The Weeknd|Shape of You Ed Sheeran|Bohemian Rhapsody Queen|Hotel California Eagles|Billie Jean Michael Jackson|Smells Like Teen Spirit Nirvana|Rolling in the Deep Adele|Bad Guy Billie Eilish|As It Was Harry Styles|Levitating Dua Lipa|Stay The Kid LAROI Justin Bieber|Sicko Mode Travis Scott|Lose Yourself Eminem|HUMBLE. Kendrick Lamar|Empire State of Mind Jay-Z Alicia Keys|Sunflower Post Malone Swae Lee|Old Town Road Lil Nas X|Uptown Funk Mark Ronson Bruno Mars|Dreams Fleetwood Mac|Here Comes the Sun The Beatles|Wish You Were Here Pink Floyd|Stairway to Heaven Led Zeppelin|Africa Toto|Take On Me a-ha|Mr. Brightside The Killers|Creep Radiohead|Wonderwall Oasis|Yellow Coldplay|Do I Wanna Know Arctic Monkeys|The Less I Know the Better Tame Impala|Heat Waves Glass Animals|drivers license Olivia Rodrigo|Anti-Hero Taylor Swift|Cruel Summer Taylor Swift|Flowers Miley Cyrus|Espresso Sabrina Carpenter|Birds of a Feather Billie Eilish|Die With A Smile Lady Gaga Bruno Mars|Despacito Luis Fonsi|Tití Me Preguntó Bad Bunny|Bzrp Music Sessions Vol. 53 Shakira|La Bamba Ritchie Valens|Dynamite BTS|How You Like That BLACKPINK|Gangnam Style PSY|Idol YOASOBI|Lemon Kenshi Yonezu|Kesariya Arijit Singh|Tum Hi Ho Arijit Singh|Chaiyya Chaiyya Sukhwinder Singh|Kal Ho Naa Ho Sonu Nigam|Brown Munde AP Dhillon|Excuses AP Dhillon|Pasoori Ali Sethi Shae Gill|Apna Bana Le Arijit Singh|Jhoome Jo Pathaan Arijit Singh|Tujhe Dekha To Kumar Sanu Lata Mangeshkar|Calm Down Rema Selena Gomez|Essence Wizkid Tems|Waka Waka Shakira|Clair de Lune Debussy|Time Hans Zimmer|Experience Ludovico Einaudi|Redbone Childish Gambino|Pink + White Frank Ocean|Motion Sickness Phoebe Bridgers|Skinny Love Bon Iver|Holocene Bon Iver|Space Song Beach House|505 Arctic Monkeys|Sweater Weather The Neighbourhood|Riptide Vance Joy|Ho Hey The Lumineers|Take Me to Church Hozier|Someone Like You Adele|Hallelujah Jeff Buckley|Fast Car Tracy Chapman|Under Pressure Queen David Bowie|Don't Stop Believin' Journey|Sweet Child O' Mine Guns N' Roses""".split("|")

import subprocess
def get(url):
    for attempt in range(3):
        try:
            out = subprocess.run(["curl", "-s", "-m", "20", "-A", "LyricsCoverageCheck/0.1", "-w", "\n%{http_code}", url],
                                 capture_output=True, text=True, timeout=30).stdout
            body, _, code = out.rpartition("\n")
            code = int(code or 0)
            if code == 404: return 404, None
            if code == 200: return 200, json.loads(body)
        except Exception:
            pass
        time.sleep(3 * (attempt + 1))
    return 0, None

def norm(s):
    s = unicodedata.normalize("NFKD", s.lower())
    return "".join(c for c in s if c.isalnum())

VERSION = r"(remaster(ed)?|version|edit|mix|mono|stereo|deluxe|anniversary|bonus|single|explicit|clean|from |feat\.?|featuring|with |soundtrack|original|album|reissue|expanded|edition)"
def clean_title(t):
    t = re.sub(r"\s*[\(\[][^\)\]]*" + VERSION + r"[^\)\]]*[\)\]]", "", t, flags=re.I)
    t = re.sub(r"\s+-\s+[^-]*" + VERSION + r".*$", "", t, flags=re.I)
    return t.strip() or t
def primary_artist(a):
    return re.split(r",| & | feat\.? | featuring | x | with | and ", a, flags=re.I)[0].strip()

def has_synced(r): return bool(r and (r.get("syncedLyrics") or r.get("lyricsfile")))
def word(r): return bool(r and r.get("hasWordSync"))

def old(track):
    q = urllib.parse.urlencode({"track_name": track["title"], "artist_name": track["artist"], "album_name": track["album"], "duration": int(track["duration"])})
    code, r = get("https://lrclib.net/api/get?" + q)
    if code == 200 and has_synced(r): return ("word" if word(r) else "line")
    code, rs = get("https://lrclib.net/api/search?" + urllib.parse.urlencode({"q": f'{track["title"]} {track["artist"]}'}))
    for c in rs or []:
        if has_synced(c) and norm(c["trackName"]) == norm(track["title"]) and norm(c["artistName"]) == norm(track["artist"]) and abs((c.get("duration") or 0) - track["duration"]) <= 3:
            return ("word" if word(c) else "line")
    return "none"

def new(track):
    title, artist, dur = track["title"], track["artist"], track["duration"]
    ct, pa = clean_title(title), primary_artist(artist)
    pool, instrumental, plain = [], False, False
    q = urllib.parse.urlencode({"track_name": title, "artist_name": artist, "album_name": track["album"], "duration": int(dur)})
    code, r = get("https://lrclib.net/api/get?" + q)
    if code == 200 and r: pool.append(r)
    if not (pool and word(pool[0]) and has_synced(pool[0])):
        seen = set()
        for params in ({"track_name": title, "artist_name": artist}, {"track_name": ct, "artist_name": pa}, {"q": f"{ct} {pa}"}):
            key = tuple(sorted(params.items()))
            if key in seen: continue
            seen.add(key)
            code, rs = get("https://lrclib.net/api/search?" + urllib.parse.urlencode(params))
            pool += rs or []
            if any(ok(c, ct, pa, dur) and word(c) for c in pool): break
    best = None
    for c in pool:
        if not ok(c, ct, pa, dur):
            continue
        if c.get("instrumental"): instrumental = True
        if not has_synced(c):
            plain = plain or bool(c.get("plainLyrics")); continue
        score = (1 if word(c) else 0, -abs((c.get("duration") or 0) - dur))
        if best is None or score > best[0]: best = (score, c)
    if best: return ("word" if word(best[1]) else "line")
    return "instrumental" if instrumental else ("plain-only" if plain else "none")

def ok(c, ct, pa, dur):
    t, a = norm(clean_title(c.get("trackName") or "")), norm(c.get("artistName") or "")
    nt, na = norm(ct), norm(pa)
    if not nt or not na: return False
    title_ok = t == nt
    artist_ok = na in a or norm(primary_artist(c.get("artistName") or "")) == na
    return title_ok and artist_ok and abs((c.get("duration") or 0) - dur) <= 3

rows = []
for i, term in enumerate(SONGS):
    code, d = get("https://itunes.apple.com/search?" + urllib.parse.urlencode({"term": term, "entity": "song", "limit": 5}))
    time.sleep(3.2)
    if not d or not d.get("results"):
        rows.append({"query": term, "error": "no catalogue match"}); continue
    # The plainest title among the top results is the recording most people play.
    r = min(d["results"], key=lambda x: len(x.get("trackName", "")))
    track = {"title": r["trackName"], "artist": r["artistName"], "album": r.get("collectionName", ""), "duration": r.get("trackTimeMillis", 0) / 1000}
    track["old"] = old(track); track["new"] = new(track); track["query"] = term
    rows.append(track)
    print(i + 1, track["title"], "|", track["artist"], "|", round(track["duration"]), "| old:", track["old"], "| new:", track["new"], flush=True)
    json.dump(rows, open(OUT, "w"), ensure_ascii=False, indent=1)
got = [r for r in rows if "old" in r]
def count(k, v): return sum(1 for r in got if r[k] in v)
print(f"songs {len(got)}  old: timed {count('old',('word','line'))} word {count('old',('word',))}   new: timed {count('new',('word','line'))} word {count('new',('word',))} instrumental {count('new',('instrumental',))} plain-only {count('new',('plain-only',))}")
