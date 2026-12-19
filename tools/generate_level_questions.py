#!/usr/bin/env python3
"""Seviye belirleme testi için taslak soruları üretir (FR-02).

Her bölüm dosyasında (Content/<bölüm>.json) sıklık sırasına göre ilk 7 temel, 7 akademik ve
6 alan kelimesi için 5 şıklı bir anlam sorusu yazar. Çeldiriciler aynı bölümün, mümkünse aynı
bandın Türkçe anlamlarıdır. Daha önce onaylanmış (approved: true) seviye soruları korunur;
taslaklar yeniden üretilir. Üretilen sorular kontrolcü onayına kadar "approved": false kalır.

Kullanım: python3 tools/generate_level_questions.py [Content dizini]
"""
import hashlib
import json
import random
import sys
from pathlib import Path

PER_BAND = {"temel": 7, "akademik": 7, "alan": 6}


def generate(path: Path) -> int:
    doc = json.loads(path.read_text(encoding="utf-8"))
    words = sorted(doc["words"], key=lambda w: w["rank"])
    kept = [q for q in doc["questions"] if q["kind"] != "seviye" or q.get("approved")]
    approved_words = {q.get("word") for q in kept if q["kind"] == "seviye"}
    new = []
    for band, count in PER_BAND.items():
        in_band = [w for w in words if w["band"] == band]
        have = sum(1 for q in kept if q["kind"] == "seviye" and q.get("word") in {w["id"] for w in in_band})
        for w in in_band:
            if have >= count:
                break
            if w["id"] in approved_words:
                continue
            correct = w["meanings"][0]
            rng = random.Random(int(hashlib.sha1(w["id"].encode()).hexdigest(), 16))
            pool = [x["meanings"][0] for x in in_band if x["id"] != w["id"]]
            pool += [x["meanings"][0] for x in words if x["band"] != band]
            seen, distractors = {correct.lower()}, []
            for m in pool:
                if m.lower() not in seen:
                    seen.add(m.lower())
                    distractors.append(m)
                if len(distractors) == 4:
                    break
            if len(distractors) < 4:
                raise SystemExit(f"{path.name}: {w['id']} için yeterli çeldirici yok")
            options = distractors + [correct]
            rng.shuffle(options)
            new.append({
                "id": f"{w['id']}-lv",
                "kind": "seviye",
                "word": w["id"],
                "text": f"“{w['word']}” kelimesinin anlamı nedir?",
                "options": options,
                "answer": options.index(correct),
                "explanation": f"{w['word']}: {', '.join(w['meanings'])}",
                "approved": False,
            })
            have += 1
    doc["questions"] = kept + new
    path.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return len(new)


def main() -> None:
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "Content"
    for name in ("saglik", "fen", "sosyal", "yds"):
        n = generate(root / f"{name}.json")
        print(f"{name}: {n} taslak seviye sorusu")


if __name__ == "__main__":
    main()
