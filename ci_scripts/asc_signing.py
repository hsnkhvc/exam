#!/usr/bin/env python3
"""TestFlight iş akışı için geçici App Store imzası (Mac ve kayıtlı cihaz gerekmez).

  setup   : RSA anahtarı ve CSR üretir, App Store Connect API ile bir dağıtım sertifikası ve
            her bundle ID için App Store profili oluşturur; sertifikayı geçici anahtarlığa,
            profilleri Xcode'un klasörüne kurar. Oluşturulanların kimliklerini state dosyasına yazar.
  cleanup : setup'ın oluşturduğu profilleri siler, sertifikayı iptal eder (sertifika sınırına
            takılmamak için). Yüklenmiş derlemeler bundan etkilenmez.

Ortam: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, RUNNER_TEMP, GITHUB_RUN_ID, GITHUB_ENV.
"""
import base64, json, os, subprocess, sys, time, urllib.error, urllib.request
from pathlib import Path

import jwt
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives.serialization import pkcs12
from cryptography.x509.oid import NameOID

API = "https://api.appstoreconnect.apple.com/v1"
TMP = Path(os.environ["RUNNER_TEMP"])
STATE = TMP / "asc_signing_state.json"
KEYCHAIN = TMP / "signing.keychain-db"
TARGETS = {"APP_PROFILE_NAME": "com.hkahveci.akademikkelime",
           "WIDGET_PROFILE_NAME": "com.hkahveci.akademikkelime.widget"}


def token():
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      Path(os.environ["ASC_KEY_PATH"]).read_text(), algorithm="ES256",
                      headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method,
                                 data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode()
        raise SystemExit(f"::error::{method} {path} → HTTP {e.code}: {detail[:800]}")


def sh(*args):
    subprocess.run(args, check=True)


def setup():
    run = os.environ.get("GITHUB_RUN_ID", str(int(time.time())))
    state = {"profiles": [], "certificate": None}

    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    csr = (x509.CertificateSigningRequestBuilder()
           .subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, f"CI {run}")]))
           .sign(key, hashes.SHA256()))
    csr_pem = csr.public_bytes(serialization.Encoding.PEM).decode()
    cert = call("POST", "/certificates", {"data": {"type": "certificates", "attributes": {
        "certificateType": "DISTRIBUTION", "csrContent": csr_pem}}})["data"]
    state["certificate"] = cert["id"]
    STATE.write_text(json.dumps(state))
    der = base64.b64decode(cert["attributes"]["certificateContent"])
    ou = x509.load_der_x509_certificate(der).subject.get_attributes_for_oid(NameOID.ORGANIZATIONAL_UNIT_NAME)
    print(f"Dağıtım sertifikası oluşturuldu: {cert['attributes'].get('name')} (ekip {ou[0].value if ou else '?'})")

    # Geçici anahtarlık ve p12
    password = base64.urlsafe_b64encode(os.urandom(18)).decode()
    p12 = TMP / "dist.p12"
    p12.write_bytes(pkcs12.serialize_key_and_certificates(
        b"ci", key, x509.load_der_x509_certificate(der), None,
        # macOS `security` yalnızca eski PKCS12 şifrelemesini (3DES + SHA1 MAC) okuyabiliyor.
        serialization.PrivateFormat.PKCS12.encryption_builder()
        .kdf_rounds(50000)
        .key_cert_algorithm(pkcs12.PBES.PBESv1SHA1And3KeyTripleDESCBC)
        .hmac_hash(hashes.SHA1())
        .build(password.encode())))
    sh("security", "create-keychain", "-p", password, str(KEYCHAIN))
    sh("security", "set-keychain-settings", "-lut", "21600", str(KEYCHAIN))
    sh("security", "unlock-keychain", "-p", password, str(KEYCHAIN))
    sh("security", "import", str(p12), "-k", str(KEYCHAIN), "-P", password, "-T", "/usr/bin/codesign", "-T", "/usr/bin/security")
    sh("security", "set-key-partition-list", "-S", "apple-tool:,apple:,codesign:", "-s", "-k", password, str(KEYCHAIN))
    existing = subprocess.run(["security", "list-keychains", "-d", "user"], capture_output=True, text=True).stdout
    sh("security", "list-keychains", "-d", "user", "-s", str(KEYCHAIN), *[k.strip().strip('"') for k in existing.split()])
    p12.unlink()

    dirs = [Path.home() / "Library/MobileDevice/Provisioning Profiles",
            Path.home() / "Library/Developer/Xcode/UserData/Provisioning Profiles"]
    for d in dirs:
        d.mkdir(parents=True, exist_ok=True)
    env_lines, export_map = [], {}
    for var, identifier in TARGETS.items():
        found = call("GET", f"/bundleIds?filter[identifier]={identifier}&limit=50")["data"]
        match = [b for b in found if b["attributes"]["identifier"] == identifier]
        if not match:
            raise SystemExit(f"::error::{identifier} bundle ID'si developer hesabında bulunamadı")
        name = f"CI {run} {identifier}"
        prof = call("POST", "/profiles", {"data": {"type": "profiles",
            "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
            "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": match[0]["id"]}},
                              "certificates": {"data": [{"type": "certificates", "id": cert["id"]}]}}}})["data"]
        state["profiles"].append(prof["id"])
        STATE.write_text(json.dumps(state))
        content = base64.b64decode(prof["attributes"]["profileContent"])
        uuid = prof["attributes"]["uuid"]
        for d in dirs:
            (d / f"{uuid}.mobileprovision").write_bytes(content)
        env_lines.append(f"{var}={name}")
        export_map[identifier] = name
        print(f"Profil kuruldu: {name}")
    (TMP / "profiles.json").write_text(json.dumps(export_map))
    with open(os.environ["GITHUB_ENV"], "a") as f:
        f.write("\n".join(env_lines) + "\n")


def cleanup():
    if not STATE.exists():
        return
    state = json.loads(STATE.read_text())
    for pid in state["profiles"]:
        try:
            call("DELETE", f"/profiles/{pid}")
        except SystemExit as e:
            print(e)
    if state["certificate"]:
        try:
            call("DELETE", f"/certificates/{state['certificate']}")
            print("Geçici dağıtım sertifikası iptal edildi.")
        except SystemExit as e:
            print(e)
    subprocess.run(["security", "delete-keychain", str(KEYCHAIN)])


if __name__ == "__main__":
    {"setup": setup, "cleanup": cleanup}[sys.argv[1]]()
