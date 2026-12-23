#!/usr/bin/env python3
"""Deneme sınavlarının kontrol listelerini üretir: docs/kontrol/deneme-<bölüm>-<sıra>.md

Önce sorular (yanıtsız), sonra yanıt anahtarı ve açıklamalar gelir; kontrol eden kişi önce kendisi çözer.
Listeler elle düzenlenmez. `--changed <commit>` verilirse o commit'ten bu yana şıkkı değişen anlama
soruları da docs/kontrol/degisen-anlama-sorulari.md dosyasına yazılır.

Kullanım: python3 tools/mock_review_sheets.py [--changed <commit>]
"""
import glob
import json
import subprocess
import sys

SECTIONS = {"saglik": "YÖKDİL Sağlık", "fen": "YÖKDİL Fen", "sosyal": "YÖKDİL Sosyal", "yds": "Genel YDS"}
KINDS = {
    "kelime": ("Kelime", "Boş bırakılan yere uygun ifadeyi bulunuz."),
    "dilbilgisi": ("Dil bilgisi", "Boş bırakılan yere uygun ifadeyi bulunuz."),
    "cloze": ("Paragraf boşluğu", "Parçada numaralı yerlere uygun ifadeyi bulunuz."),
    "cumle-tamamlama": ("Cümle tamamlama", "Cümleyi uygun şekilde tamamlayan ifadeyi bulunuz."),
    "ceviri-en-tr": ("Çeviri (İngilizce → Türkçe)", "Anlamca en yakın Türkçe cümleyi bulunuz."),
    "ceviri-tr-en": ("Çeviri (Türkçe → İngilizce)", "Anlamca en yakın İngilizce cümleyi bulunuz."),
    "okuma": ("Okuma", "Soruları parçaya göre yanıtlayınız."),
    "diyalog": ("Diyalog", "Konuşmada boş bırakılan yere uygun ifadeyi bulunuz."),
    "yakin-anlam": ("Yakın anlam", "Verilen cümleye anlamca en yakın cümleyi bulunuz."),
    "paragraf-tamamlama": ("Paragraf tamamlama", "Boş bırakılan yere uygun cümleyi bulunuz."),
    "anlam-bozan": ("Anlam bütünlüğü", "Parçanın anlam bütünlüğünü bozan cümleyi bulunuz."),
}
GUIDE = """Lütfen önce soruları yanıt anahtarına bakmadan çözün, sonra 2. bölümle karşılaştırın. Her soruda şunlara bakın:

1. Yanıtınız anahtarla aynı mı?
2. İkinci bir şık da doğru sayılabilir mi?
3. İngilizce ve Türkçe doğru ve doğal mı?
4. Verilen bilgi ve açıklama doğru mu?
5. Zorluk gerçek sınava uygun mu?

Yalnızca sorunlu soruları bildirmeniz yeterli: **soru numarası, sorun, önerdiğiniz düzeltme.**
"""


def text(s):
    """Boşluk çizgilerini ve satır sonlarını Markdown'da olduğu gibi gösterir."""
    return s.replace("*", r"\*").replace("_", r"\_").replace("----", r"\_\_\_\_\_").replace("\n", "  \n")


def options(opts):
    return "  \n".join(f"{'ABCDE'[i]}) {text(o)}" for i, o in enumerate(opts))


def mock_sheet(path):
    exam = json.load(open(path, encoding="utf-8"))
    out = [f"# {SECTIONS[exam['section']]} · {exam['title']}: kontrol listesi", "", GUIDE, "## 1. bölüm: Sorular", ""]
    key, last = ["## 2. bölüm: Yanıtlar ve açıklamalar", "", "| Soru | Yanıt | Açıklama |", "| --- | --- | --- |"], None
    for g in exam["groups"]:
        title, how = KINDS[g["kind"]]
        if g["kind"] != last:
            out += [f"### {title}", "", f"*{how}*", ""]
            last = g["kind"]
        if g.get("passage"):
            nums = [q["number"] for q in g["questions"]]
            out += [f"#### Parça ({nums[0]}–{nums[-1]})", "", "> " + text(g["passage"]).replace("  \n", "  \n> "), ""]
        for q in g["questions"]:
            prompt = text(q["prompt"]) or f"Parçadaki ({q['number']}) numaralı boşluk"
            out += [f"**{q['number']}.** {prompt}", "", options(q["options"]), ""]
            key.append(f"| {q['number']} | {'ABCDE'[q['answer']]} | {text(q['explanation']).replace('|', '/')} |")
    name = f"docs/kontrol/deneme-{exam['section']}-{exam['order']}.md"
    open(name, "w", encoding="utf-8").write("\n".join(out + key) + "\n")
    return name, len(key) - 4


def changed_sheet(commit):
    out, n = ["# Şıkkı değişen anlama soruları", "",
              "Bu sorularda yalnızca birer yanlış şık uzatıldı; doğru yanıtlar değişmedi. Lütfen yeni şıkkın "
              "yanlış kaldığını ve dilinin doğal olduğunu kontrol edin.", ""], 0
    for section, title in SECTIONS.items():
        path = f"Content/{section}.json"
        new = json.load(open(path, encoding="utf-8"))
        old = json.loads(subprocess.run(["git", "show", f"{commit}:{path}"], capture_output=True, text=True, check=True).stdout)
        before = {q["id"]: q for q in old["questions"]}
        pars = {p["id"]: p for p in new["paragraphs"]}
        items = [q for q in new["questions"] if before.get(q["id"], q)["options"] != q["options"]]
        if not items:
            continue
        out += [f"## {title}", ""]
        for q in items:
            n += 1
            p = pars[q["paragraph"]] if "paragraph" in q else next(p for p in pars.values() if q["id"].startswith(p["id"] + "-"))
            ans = next(q[k] for k in ("answerIndex", "answer") if k in q)
            diff = [i for i, (a, b) in enumerate(zip(before[q["id"]]["options"], q["options"])) if a != b]
            out += [f"### {n}. {p['title']} ({q['id']})", "", "> " + " ".join(s["en"] for s in p["sentences"]), "",
                    f"**{text(q['text'])}**", "", options(q["options"]), "",
                    f"Doğru yanıt: **{'ABCDE'[ans]}** · Değişen şık: **{', '.join('ABCDE'[i] for i in diff)}**", ""]
    name = "docs/kontrol/degisen-anlama-sorulari.md"
    open(name, "w", encoding="utf-8").write("\n".join(out))
    return name, n


if __name__ == "__main__":
    for path in sorted(glob.glob("Content/deneme/*.json")):
        print(*mock_sheet(path))
    if sys.argv[1:2] == ["--changed"]:
        print(*changed_sheet(sys.argv[2]))
