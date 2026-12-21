#!/usr/bin/env python3
"""Deneme kaynaklarını (tools/deneme/*.json) uygulama biçimine çevirir: Content/deneme/<bölüm>-<n>.json.

Kaynak biçimi (bir deneme birden çok parça dosyasına bölünebilir: saglik-1.a.json, saglik-1.b.json):
  {"section": "saglik", "order": 1, "title": "Deneme 1", "free": true,
   "groups": [{"kind": "kelime", "passage": "...", "items": [
       {"q": "soru", "o": ["DOĞRU", "çeldirici", ...], "e": "açıklama"},
       {"q": "(I) ... (V) ...", "o": ["I", "II", "III", "IV", "V"], "a": 2, "fixed": true, "e": "..."}]}]}

- Normal sorularda doğru şık her zaman ilk sıradadır; betik şıkları karıştırır ve doğru yanıtları
  A–E arasında eşit dağıtır (art arda en çok 3 aynı harf).
- Cloze parçalarında boşluklar {1}..{n} ile yazılır; betik bunları "(17) ----" gibi soru numarasına çevirir.
- Aynı kaynak her çalıştırmada aynı çıktıyı verir.
"""
import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "deneme"
OUT = ROOT / "Content" / "deneme"
VERSION = "2026.12.22"


def targets(n_free, fixed_answers, seed):
    """n_free soruya, fixed_answers ile birlikte A–E'yi eşitleyen hedef harfler."""
    total = n_free + len(fixed_answers)
    per = [total // 5 + (1 if i < total % 5 else 0) for i in range(5)]
    for a in fixed_answers:
        per[a] -= 1
    pool = [i for i in range(5) for _ in range(max(per[i], 0))]
    while len(pool) < n_free:
        pool.append(len(pool) % 5)
    rng = random.Random(seed)
    for _ in range(10000):
        rng.shuffle(pool)
        if all(len(set(pool[i:i + 4])) > 1 for i in range(len(pool) - 3)):
            return pool
    return pool


def load_source(paths):
    """Bir denemenin parçaları (saglik-1.a.json, saglik-1.b.json …) sırayla birleştirilir."""
    src = None
    for p in sorted(paths):
        part = json.loads(p.read_text(encoding="utf-8"))
        if src is None:
            src = part
        else:
            src["groups"].extend(part["groups"])
    return src


def build(paths):
    src = load_source(paths)
    sec, order = src["section"], src["order"]
    exam_id = f"{sec}-{order}"
    items = [it for g in src["groups"] for it in g["items"]]
    fixed = [it["a"] for it in items if it.get("fixed")]
    goal = iter(targets(len(items) - len(fixed), fixed, exam_id))
    rng = random.Random(exam_id + "-o")
    number = 0
    groups = []
    for g in src["groups"]:
        questions = []
        passage = g.get("passage")
        first = number + 1
        for it in g["items"]:
            number += 1
            opts = list(it["o"])
            if it.get("fixed"):
                answer = it["a"]
            else:
                correct, rest = opts[0], opts[1:]
                rng.shuffle(rest)
                answer = next(goal)
                opts = rest[:answer] + [correct] + rest[answer:]
            questions.append({
                "id": f"{exam_id}-q{number:02d}",
                "number": number,
                "prompt": it.get("q", ""),
                "options": opts,
                "answer": answer,
                "explanation": it["e"],
            })
        if passage and g["kind"] == "cloze":
            passage = re.sub(r"\{(\d+)\}", lambda m: f"({first + int(m.group(1)) - 1}) ----", passage)
        group = {"kind": g["kind"], "questions": questions}
        if passage:
            group["passage"] = passage
        groups.append(group)
    exam = {"id": exam_id, "section": sec, "order": order, "title": src.get("title", f"Deneme {order}"),
            "minutes": 180, "free": src.get("free", False), "version": VERSION, "groups": groups}
    OUT.mkdir(parents=True, exist_ok=True)
    out = OUT / f"{exam_id}.json"
    out.write_text(json.dumps(exam, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    letters = [q["answer"] for g in groups for q in g["questions"]]
    print(f"{out.relative_to(ROOT)}: {number} soru, şık dağılımı",
          {l: letters.count(i) for i, l in enumerate("ABCDE")})


if __name__ == "__main__":
    wanted = set(sys.argv[1:])
    exams = {}
    for p in sorted(SRC.glob("*.json")):
        exams.setdefault(p.name.split(".")[0], []).append(p)
    for name, parts in exams.items():
        if not wanted or name in wanted:
            build(parts)
