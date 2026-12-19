#!/usr/bin/env python3
"""CI yardımcı betiği: xcresult özetini ve ekran görüntülerini iş günlüğüne yazar.

Artefaktlara erişilemeyen ortamlarda sonuçları günlükten okuyabilmek için ekran görüntüleri
küçültülüp base64 olarak "===SHOT ad===" ... "===END===" işaretleri arasında basılır.
Kullanım: print_test_results.py <xcresult> <dışa aktarılan ek klasörü>
"""
import base64
import json
import pathlib
import subprocess
import sys

result, attachments = sys.argv[1], pathlib.Path(sys.argv[2])

summary = subprocess.run(["xcrun", "xcresulttool", "get", "test-results", "summary", "--path", result],
                         capture_output=True, text=True)
print("=== TEST ÖZETİ ===")
try:
    data = json.loads(summary.stdout)
    print(json.dumps({k: data.get(k) for k in ("result", "totalTestCount", "passedTests", "failedTests", "devicesAndConfigurations")},
                     ensure_ascii=False, indent=1)[:3000])
    for f in data.get("testFailures", []):
        print("HATA:", f.get("testName"), "|", f.get("targetName"), "|", f.get("failureText"))
except Exception:
    print(summary.stdout[:3000], summary.stderr[:2000])

manifest = attachments / "manifest.json"
if not manifest.exists():
    sys.exit(0)
small = attachments / "small"
small.mkdir(exist_ok=True)
for test in json.loads(manifest.read_text()):
    for att in test.get("attachments", []):
        name = att.get("suggestedHumanReadableName", att["exportedFileName"])
        src = attachments / att["exportedFileName"]
        if not src.suffix.lower() in (".png", ".jpg", ".jpeg"):
            continue
        dst = small / (src.stem + ".jpg")
        subprocess.run(["sips", "-Z", "640", "-s", "format", "jpeg", "-s", "formatOptions", "55", str(src), "--out", str(dst)],
                       capture_output=True)
        if dst.exists():
            label = f"{test.get('testIdentifier', '')}|{name}"
            print(f"===SHOT {label}===")
            print(base64.b64encode(dst.read_bytes()).decode())
            print("===END===")
