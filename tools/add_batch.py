#!/usr/bin/env python3
"""Bir içerik partisini bölüm dosyasına ekler ve kontrolcü için onay listesi üretir.

Parti dosyası (icerik-partileri/<bölüm>-<no>.json) yazım kolaylığı için kimliksizdir:

{
  "section": "saglik", "batch": "01",
  "words": [{"band": "temel", "word": "affect", "pos": "verb", "meanings": ["etkilemek"],
             "patterns": [["affect health", "sağlığı etkilemek"], ...],
             "example": ["Air pollution can affect ...", "Hava kirliliği ..."], "synonyms": ["influence"]}],
  "paragraphs": [{"title": "...", "sentences": [["en", "tr"], ...],
                  "targets": [["kelime", "metindeki biçim"], ...],
                  "questions": [{"kind": "anaFikir|cikarim|baglam", "text": "...", "options": [...5],
                                 "answer": 0, "explanation": "...", "word": "bağlam sorusunun kelimesi"}]}]
}

Araç kalıcı kimlikleri (<önek>-0001, <önek>-p001, <paragraf>-q1) ve sıklık sırasını sürdürür, şıkları
kimliğe bağlı olarak karıştırır, kelime–paragraf bağlantılarını kurar. Yeni kayıtlar "approved": false
olarak eklenir. Ardından docs/kontrol/<bölüm>-parti-<no>.md onay listesini yazar.

Kullanım: python3 tools/add_batch.py icerik-partileri/saglik-01.json
"""
import hashlib
import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PREFIX = {"saglik": "sag", "fen": "fen", "sosyal": "sos", "yds": "yds"}


def shuffled(options, correct_index, seed):
    correct = options[correct_index]
    opts = list(options)
    random.Random(int(hashlib.sha1(seed.encode()).hexdigest(), 16)).shuffle(opts)
    return opts, opts.index(correct)


def main(batch_path: Path) -> None:
    batch = json.loads(batch_path.read_text(encoding="utf-8"))
    section = batch["section"]
    pre = PREFIX[section]
    content_path = ROOT / "Content" / f"{section}.json"
    doc = json.loads(content_path.read_text(encoding="utf-8"))

    by_word = {w["word"].lower(): w for w in doc["words"]}
    next_word = max((int(w["id"].split("-")[-1]) for w in doc["words"]), default=0) + 1
    next_rank = max((w["rank"] for w in doc["words"]), default=0) + 1
    next_par = max((int(p["id"].split("-p")[-1]) for p in doc["paragraphs"]), default=0) + 1
    next_order = max((p["order"] for p in doc["paragraphs"]), default=0) + 1

    new_words, new_paragraphs, new_questions = [], [], []
    for w in batch["words"]:
        key = w["word"].lower()
        if key in by_word:
            raise SystemExit(f"“{w['word']}” bu bölümde zaten var ({by_word[key]['id']})")
        rec = {
            "id": f"{pre}-{next_word:04d}", "band": w["band"], "word": w["word"], "pos": w["pos"],
            "meanings": w["meanings"],
            "patterns": [{"en": en, "tr": tr} for en, tr in w["patterns"]],
            "example": {"en": w["example"][0], "tr": w["example"][1]},
            "synonyms": w.get("synonyms", []), "paragraphs": [], "rank": next_rank, "approved": False,
        }
        next_word += 1
        next_rank += 1
        by_word[key] = rec
        new_words.append(rec)
        doc["words"].append(rec)

    for p in batch["paragraphs"]:
        pid = f"{pre}-p{next_par:03d}"
        qids = []
        for i, q in enumerate(p["questions"], 1):
            qid = f"{pid}-q{i}"
            options, answer = shuffled(q["options"], q["answer"], qid)
            rec = {"id": qid, "kind": q["kind"], "paragraph": pid, "text": q["text"], "options": options,
                   "answer": answer, "explanation": q["explanation"], "approved": False}
            if q.get("word"):
                rec["word"] = by_word[q["word"].lower()]["id"]
            new_questions.append(rec)
            doc["questions"].append(rec)
            qids.append(qid)
        targets = []
        for word, form in p["targets"]:
            w = by_word.get(word.lower())
            if w is None:
                raise SystemExit(f"{pid}: hedef kelime “{word}” bölümde yok")
            targets.append({"word": w["id"], "form": form})
            if pid not in w["paragraphs"]:
                w["paragraphs"].append(pid)
        rec = {"id": pid, "order": next_order, "title": p["title"],
               "sentences": [{"en": en, "tr": tr} for en, tr in p["sentences"]],
               "targets": targets, "questions": qids, "approved": False}
        next_par += 1
        next_order += 1
        new_paragraphs.append(rec)
        doc["paragraphs"].append(rec)

    content_path.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    write_review_sheet(section, batch.get("batch", "?"), new_words, new_paragraphs, new_questions, doc)
    print(f"{section}: {len(new_words)} kelime, {len(new_paragraphs)} paragraf, {len(new_questions)} soru eklendi")


def write_review_sheet(section, batch_no, words, paragraphs, questions, doc):
    by_id = {w["id"]: w for w in doc["words"]}
    out = ROOT / "docs" / "kontrol" / f"{section}-parti-{batch_no}.md"
    out.parent.mkdir(parents=True, exist_ok=True)
    L = [f"# Kontrol listesi: {section} · parti {batch_no}", "",
         "Her satırı kontrol edin; doğruysa kutuyu işaretleyin, değilse “Not” sütununa düzeltmeyi yazın.",
         "Onaylanan kayıtlar içerik dosyasında `\"approved\": true` yapılır. Kimlikler değiştirilmez.", "",
         f"## Kelimeler ({len(words)})", "",
         "| Onay | Kimlik | Kelime | Tür · bant | Anlam | Kalıplar | Örnek cümle | Eş anlamlılar | Not |",
         "| --- | --- | --- | --- | --- | --- | --- | --- | --- |"]
    esc = lambda s: s.replace("|", "\\|")
    for w in words:
        pats = "<br>".join(f"{esc(p['en'])} — {esc(p['tr'])}" for p in w["patterns"])
        ex = f"{esc(w['example']['en'])}<br>*{esc(w['example']['tr'])}*"
        L.append(f"| ☐ | {w['id']} | **{esc(w['word'])}** | {w['pos']} · {w['band']} | {esc(', '.join(w['meanings']))} "
                 f"| {pats} | {ex} | {esc(', '.join(w['synonyms']))} | |")
    L += ["", f"## Paragraflar ({len(paragraphs)})", ""]
    qmap = {q["id"]: q for q in questions}
    letters = "ABCDE"
    for p in paragraphs:
        n = len(" ".join(s["en"] for s in p["sentences"]).split())
        L += [f"### ☐ {p['id']} · {p['title']}", "", f"{n} kelime · hedefler: " +
              ", ".join(f"{t['form']} ({by_id[t['word']]['word']})" for t in p["targets"]), "",
              "| Cümle | Çeviri |", "| --- | --- |"]
        for s in p["sentences"]:
            L.append(f"| {esc(s['en'])} | {esc(s['tr'])} |")
        L.append("")
        for qid in p["questions"]:
            q = qmap[qid]
            L.append(f"**☐ {qid} ({q['kind']})** {q['text']}")
            L.append("")
            for i, o in enumerate(q["options"]):
                mark = " ✅" if i == q["answer"] else ""
                L.append(f"- {letters[i]}) {o}{mark}")
            L += ["", f"Açıklama: {q['explanation']}", ""]
    out.write_text("\n".join(L) + "\n", encoding="utf-8")
    print(f"Onay listesi: {out.relative_to(ROOT)}")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
