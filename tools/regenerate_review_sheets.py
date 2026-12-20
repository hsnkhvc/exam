#!/usr/bin/env python3
"""Kontrol listelerini (docs/kontrol/<bölüm>-parti-NN.md) içerik dosyalarından yeniden üretir.

Listeler elle düzenlenmez; içerik düzeltildikten sonra bu betik çalıştırılır, böylece onaycı her zaman
Content/<bölüm>.json'daki güncel metni görür. Hangi kaydın hangi partide olduğu mevcut listelerdeki
kimliklerden okunur (kimlikler kalıcıdır). Hiçbir partide yer almayan kayıtlar (ilk tohum kelimeler,
ilk paragraflar) ve seviye testi soruları "parti 00" listesine yazılır.

Kullanım: python3 tools/regenerate_review_sheets.py [bölüm ...]
"""
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from add_batch import ROOT, write_review_sheet  # noqa: E402

SECTIONS = ["saglik", "fen", "sosyal", "yds"]
WORD_ROW = re.compile(r"^\| [☐☑✅] \| ([a-z]{3}-\d{4}) \|", re.M)
PAR_HEAD = re.compile(r"^### [☐☑✅] ([a-z]{3}-p\d{3})", re.M)


def regenerate(section: str) -> None:
    doc = json.loads((ROOT / "Content" / f"{section}.json").read_text(encoding="utf-8"))
    words = {w["id"]: w for w in doc["words"]}
    pars = {p["id"]: p for p in doc["paragraphs"]}
    questions = doc["questions"]
    sheets = sorted((ROOT / "docs" / "kontrol").glob(f"{section}-parti-*.md"))
    seen_w, seen_p = set(), set()
    plan = []
    for sheet in sheets:
        no = sheet.stem.rsplit("-", 1)[-1]
        if no == "00":
            continue
        text = sheet.read_text(encoding="utf-8")
        wids = [i for i in WORD_ROW.findall(text) if i in words]
        pids = [i for i in PAR_HEAD.findall(text) if i in pars]
        seen_w.update(wids)
        seen_p.update(pids)
        plan.append((no, wids, pids))
    rest_w = [w for w in doc["words"] if w["id"] not in seen_w]
    rest_p = [p for p in doc["paragraphs"] if p["id"] not in seen_p]
    level = [q for q in questions if q["kind"] == "seviye"]
    if rest_w or rest_p or level:
        plan.insert(0, ("00", [w["id"] for w in rest_w], [p["id"] for p in rest_p]))
    for no, wids, pids in plan:
        ws = [words[i] for i in wids]
        ps = [pars[i] for i in pids]
        qids = {qid for p in ps for qid in p["questions"]}
        qs = [q for q in questions if q["id"] in qids]
        write_review_sheet(section, no, ws, ps, qs, doc)
        if no == "00":
            append_level_questions(section, level, words)


def append_level_questions(section, level, words):
    out = ROOT / "docs" / "kontrol" / f"{section}-parti-00.md"
    letters = "ABCDE"
    L = ["", f"## Seviye testi soruları ({len(level)})", "",
         "Her soru bir kelimenin anlamını sorar; doğru şık kelimenin ilk anlamıdır, çeldiriciler aynı bölümün "
         "başka kelimelerinin anlamlarıdır. Hiçbir çeldirici kelimenin başka bir doğru anlamı olmamalıdır.", ""]
    for q in level:
        w = words.get(q.get("word"), {})
        L.append(f"**☐ {q['id']}** ({w.get('band', '?')}) {q['text']}")
        L.append("")
        for i, o in enumerate(q["options"]):
            L.append(f"- {letters[i]}) {o}{' ✅' if i == q['answer'] else ''}")
        L += ["", f"Açıklama: {q['explanation']}", ""]
    with out.open("a", encoding="utf-8") as f:
        f.write("\n".join(L))


if __name__ == "__main__":
    for s in sys.argv[1:] or SECTIONS:
        regenerate(s)
