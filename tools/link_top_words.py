#!/usr/bin/env python3
"""En sık 40 kelimeyi (rank 1–40) metninde geçtikleri paragraflara hedef kelime olarak bağlar.

İş analizi kuralı: sık kelimeler en az iki paragrafta görünmeli. İkiden az paragrafta işaretli kelimeyi, metninde
geçtiği ve en az hedefi olan paragraflara (metindeki biçimiyle) ikinci paragrafa ulaşana kadar bağlar.
Yeni bir metin yazmaz; yalnızca var olan geçişleri işaretler.

Kullanım: python3 tools/link_top_words.py saglik
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def forms(word):
    w = word.lower()
    out = {w, w + "s", w + "es", w + "ed", w + "d", w + "ing", w + "ly"}
    if w.endswith("e"):
        out |= {w[:-1] + "ing", w[:-1] + "ed"}
    if w.endswith("y") and len(w) > 2:
        out |= {w[:-1] + "ies", w[:-1] + "ied"}
    return out


def main(section):
    path = ROOT / "Content" / f"{section}.json"
    doc = json.loads(path.read_text(encoding="utf-8"))
    top = [w for w in doc["words"] if w["rank"] <= 40]
    added = 0
    for w in top:
        if len(w["paragraphs"]) >= 2:
            continue
        # En az hedefi olan paragraflardan başla; kelime ikinci paragrafına kavuşunca dur.
        for p in sorted(doc["paragraphs"], key=lambda p: len(p["targets"])):
            if len(w["paragraphs"]) >= 2:
                break
            if any(t["word"] == w["id"] for t in p["targets"]):
                continue
            taken = [t["form"].lower() for t in p["targets"]]
            text = " ".join(s["en"] for s in p["sentences"])
            found = None
            for f in sorted(forms(w["word"]), key=len, reverse=True):
                m = re.search(rf"(?<![A-Za-z]){re.escape(f)}(?![A-Za-z])", text, re.IGNORECASE)
                # Başka bir hedefin parçası olan geçişleri sayma ("blood" ⊂ "blood pressure").
                if m and not any(f in t and f != t for t in taken):
                    found = m.group(0)
                    break
            if found:
                p["targets"].append({"word": w["id"], "form": found})
                w["paragraphs"].append(p["id"])
                added += 1
    for w in top:
        w["paragraphs"].sort()
    path.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    short = [w["word"] for w in top if len(w["paragraphs"]) < 2]
    print(f"{section}: {added} bağlantı eklendi; hâlâ ikiden az paragrafta: {short}")


if __name__ == "__main__":
    main(sys.argv[1])
