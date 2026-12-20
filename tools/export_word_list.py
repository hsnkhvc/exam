#!/usr/bin/env python3
"""Bir bölümün kelime listesini aranabilir tek dosyalık HTML ve CSV olarak dışa aktarır.

Kullanım: python3 tools/export_word_list.py saglik
Çıktı: docs/kelime-listesi/<bölüm>.html ve <bölüm>.csv
"""
import csv
import html
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TITLES = {"saglik": "YÖKDİL Sağlık", "fen": "YÖKDİL Fen", "sosyal": "YÖKDİL Sosyal", "yds": "YDS"}
BANDS = {"temel": "Temel", "akademik": "Akademik", "alan": "Alan"}
POS = {"noun": "isim", "verb": "fiil", "adjective": "sıfat", "adverb": "zarf",
       "preposition": "edat", "conjunction": "bağlaç"}


def main(section):
    doc = json.loads((ROOT / "Content" / f"{section}.json").read_text(encoding="utf-8"))
    words = sorted(doc["words"], key=lambda w: w["rank"])
    titles = {p["id"]: p["title"] for p in doc["paragraphs"]}
    out = ROOT / "docs" / "kelime-listesi"
    out.mkdir(parents=True, exist_ok=True)

    with open(out / f"{section}.csv", "w", newline="", encoding="utf-8-sig") as f:
        wr = csv.writer(f)
        wr.writerow(["Sıra", "Kimlik", "Kelime", "Tür", "Bant", "Anlam", "Kalıplar", "Örnek", "Örnek (TR)", "Eş anlamlılar", "Paragraflar", "Onaylı"])
        for w in words:
            wr.writerow([w["rank"], w["id"], w["word"], POS.get(w["pos"], w["pos"]), BANDS[w["band"]], "; ".join(w["meanings"]),
                         " | ".join(f'{p["en"]} = {p["tr"]}' for p in w["patterns"]), w["example"]["en"], w["example"]["tr"],
                         ", ".join(w.get("synonyms", [])), " | ".join(titles.get(p, p) for p in w["paragraphs"]),
                         "evet" if w["approved"] else "hayır"])

    counts = {b: sum(1 for w in words if w["band"] == b) for b in BANDS}
    rows = []
    for w in words:
        e = html.escape
        pats = "".join(f'<li><b>{e(p["en"])}</b> — {e(p["tr"])}</li>' for p in w["patterns"])
        syn = f'<div class="syn">Eş anlamlı: {e(", ".join(w["synonyms"]))}</div>' if w.get("synonyms") else ""
        pars = "".join(f'<span class="par">{e(titles.get(p, p))}</span>' for p in w["paragraphs"])
        search = " ".join([w["word"], *w["meanings"], *w.get("synonyms", [])]).lower()
        rows.append(f'''<article class="w" data-band="{w["band"]}" data-s="{e(search)}">
<header><span class="rank">{w["rank"]}</span><h2>{e(w["word"])}</h2><span class="pos">{POS.get(w["pos"], w["pos"])}</span><span class="band {w["band"]}">{BANDS[w["band"]]}</span></header>
<div class="mean">{e(", ".join(w["meanings"]))}</div>
<ul class="pat">{pats}</ul>
<div class="ex">{e(w["example"]["en"])}<br><span>{e(w["example"]["tr"])}</span></div>
{syn}<div class="pars">{pars}</div></article>''')

    page = f'''<!DOCTYPE html>
<html lang="tr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>{TITLES[section]} kelime listesi</title>
<style>
:root {{ --fg:#1c1c1e; --muted:#6b6b70; --line:#e3e3e8; --bg:#fff; --card:#f7f7f9; --accent:#2f6fde;
  --temel:#2e7d32; --akademik:#2f6fde; --alan:#b4441f; }}
@media (prefers-color-scheme: dark) {{ :root {{ --fg:#f2f2f5; --muted:#a0a0a8; --line:#2c2c30; --bg:#111113; --card:#1b1b1e;
  --accent:#6b9cff; --temel:#7bc47f; --akademik:#6b9cff; --alan:#f08a63; }} }}
* {{ box-sizing:border-box }}
body {{ margin:0; font:16px/1.45 -apple-system, system-ui, sans-serif; color:var(--fg); background:var(--bg) }}
main {{ max-width:760px; margin:0 auto; padding:16px }}
h1 {{ font-size:1.5rem; margin:.2em 0 }}
.sum {{ color:var(--muted); margin-bottom:12px }}
.bar {{ position:sticky; top:0; background:var(--bg); padding:8px 0 10px; border-bottom:1px solid var(--line); z-index:1 }}
input {{ width:100%; font-size:16px; padding:10px 12px; border:1px solid var(--line); border-radius:10px; background:var(--card); color:var(--fg) }}
.f {{ display:flex; gap:6px; margin-top:8px; flex-wrap:wrap }}
.f button {{ font:inherit; font-size:.9rem; padding:6px 12px; border-radius:999px; border:1px solid var(--line); background:var(--card); color:var(--fg) }}
.f button.on {{ background:var(--accent); border-color:var(--accent); color:#fff }}
#n {{ color:var(--muted); font-size:.9rem; margin-top:6px }}
.w {{ border-bottom:1px solid var(--line); padding:14px 0 }}
.w header {{ display:flex; align-items:baseline; gap:8px; flex-wrap:wrap }}
.w h2 {{ font-size:1.2rem; margin:0 }}
.rank {{ color:var(--muted); font-size:.85rem; min-width:2.2em; font-variant-numeric:tabular-nums }}
.pos {{ color:var(--muted); font-size:.9rem; font-style:italic }}
.band {{ font-size:.75rem; font-weight:600; padding:1px 8px; border-radius:999px; border:1px solid currentColor }}
.band.temel {{ color:var(--temel) }} .band.akademik {{ color:var(--akademik) }} .band.alan {{ color:var(--alan) }}
.mean {{ font-weight:600; margin:4px 0 }}
.pat {{ margin:4px 0; padding-left:1.1em }} .pat li {{ margin:2px 0 }}
.ex {{ background:var(--card); border-radius:8px; padding:8px 10px; margin:6px 0 }}
.ex span {{ color:var(--muted) }}
.syn {{ font-size:.9rem; color:var(--muted) }}
.pars {{ display:flex; flex-wrap:wrap; gap:4px; margin-top:6px }}
.par {{ font-size:.75rem; color:var(--muted); border:1px solid var(--line); border-radius:6px; padding:1px 6px }}
</style></head><body><main>
<h1>{TITLES[section]} kelime listesi</h1>
<div class="sum">{len(words)} kelime · Temel {counts["temel"]} · Akademik {counts["akademik"]} · Alan {counts["alan"]} · {len(doc["paragraphs"])} paragraf · Sıklık sırasına göre · Kontrolcü onayı bekliyor</div>
<div class="bar"><input id="q" type="search" placeholder="Kelime ya da Türkçe anlam ara" autocomplete="off">
<div class="f"><button class="on" data-b="">Tümü</button><button data-b="temel">Temel</button><button data-b="akademik">Akademik</button><button data-b="alan">Alan</button></div>
<div id="n"></div></div>
{"".join(rows)}
</main><script>
const q=document.getElementById('q'), n=document.getElementById('n'), items=[...document.querySelectorAll('.w')];
let band='';
function run(){{ const s=q.value.trim().toLocaleLowerCase('tr'); let c=0;
  for(const el of items){{ const ok=(!band||el.dataset.band===band)&&(!s||el.dataset.s.includes(s)); el.hidden=!ok; if(ok)c++; }}
  n.textContent=c+' kelime gösteriliyor'; }}
q.addEventListener('input',run);
document.querySelectorAll('.f button').forEach(b=>b.addEventListener('click',()=>{{
  document.querySelectorAll('.f button').forEach(x=>x.classList.remove('on')); b.classList.add('on'); band=b.dataset.b; run(); }}));
run();
</script></body></html>
'''
    (out / f"{section}.html").write_text(page, encoding="utf-8")
    print(f"{section}: {len(words)} kelime → docs/kelime-listesi/{section}.html, {section}.csv")


if __name__ == "__main__":
    main(sys.argv[1])
