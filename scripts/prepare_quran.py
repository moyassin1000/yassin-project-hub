"""Prepare the original Tanzil text from a pinned, verbatim upstream snapshot."""
from pathlib import Path
from urllib.request import Request, urlopen
import hashlib
import json
import time

BASE = "https://raw.githubusercontent.com/risan/quran-json/f32a94c1d49f60ac7e2c711a67e386042bfc5a3f/data/tanzil/"
OUT = Path("assets/data/quran_uthmani.json")
SOURCES = {
    "uthmani.json": "2bcc3c57ef451465919c0324f6d8e8ff106150e9",
    "chapters.json": "c7e85d3f331927b119beabf199d41f937b977f29",
}
def get(filename):
    for attempt in range(3):
        try:
            with urlopen(Request(BASE + filename, headers={"User-Agent": "Noor Quran build/1.0"}), timeout=45) as response:
                raw = response.read()
            blob = hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()
            if blob != SOURCES[filename]:
                raise ValueError("Unexpected source blob: " + filename)
            return raw
        except Exception:
            if attempt == 2:
                raise
            time.sleep(2 ** attempt)

def build(raw, meta):
    text = json.loads(raw)
    metadata = json.loads(meta)
    surahs = []
    for row in metadata["chapters"]:
        chapter = row["id"]
        entries = text[str(chapter)]
        verses = []
        for i, v in enumerate(entries, 1):
            if v["chapter"] != chapter or v["verse"] != i or not v["text"].strip():
                raise ValueError("Invalid ayah sequence")
            # Keep the original Unicode text unchanged.
            verses.append({"numberInSurah": i, "text": v["text"]})
        if len(verses) != row["total_verses"]:
            raise ValueError("Ayah count mismatch")
        surahs.append({"number": chapter, "name": row["name"], "englishName": row["transliteration"],
                       "numberOfAyahs": row["total_verses"], "type": row["type"], "ayahs": verses})
    if [s["number"] for s in surahs] != list(range(1, 115)):
        raise ValueError("Expected all 114 surahs in order")
    if sum(len(s["ayahs"]) for s in surahs) != 6236:
        raise ValueError("Expected 6236 ayahs")
    indexes = [{"number": j["index"], "surah": j["sura"], "ayah": j["aya"]} for j in metadata["indexes"]["juzs"]]
    if [j["number"] for j in indexes] != list(range(1,31)):
        raise ValueError("Expected 30 juz starts")
    for j in indexes:
        if not (1 <= j["surah"] <= 114 and 1 <= j["ayah"] <= surahs[j["surah"]-1]["numberOfAyahs"]):
            raise ValueError("Invalid juz start")
    return {"source": BASE, "attribution": "Tanzil Quran Text, Copyright (C) 2007-2021 Tanzil Project, CC BY 3.0. See https://tanzil.net/docs/Text_License. Verbatim text; changes are not allowed.", "source_sha256": hashlib.sha256(raw).hexdigest(), "surahs": surahs, "juzs": indexes}

if __name__ == "__main__":
    result = build(get("uthmani.json"), get("chapters.json"))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(result, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print("Validated 114 surahs, 6236 ayahs, 30 juz starts; source SHA256:", result["source_sha256"])
