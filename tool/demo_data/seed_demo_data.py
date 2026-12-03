"""Kira Asistanı — sunum (demo) verisini gerçek Firebase projesine yükler.

Tüm yazmalar uygulamanın yaptığı gibi, giriş yapmış kullanıcıların kendi
kimlikleriyle ve Firestore güvenlik kurallarından geçerek yapılır (yönetici
yetkisi kullanılmaz). Yani betik aynı zamanda kuralların gerçek veriyle
çalıştığını da gösterir.

Çalıştırma (proje kökünden; Python 3, ek paket gerekmez):

    python tool/demo_data/seed_demo_data.py

Oluşturulanlar (bkz. docs/demo_senaryosu.md):
- Ev sahibi: Selin Arslan  (demo.evsahibi@example.com)
- Kiracı:    Can Öztürk    (demo.kiraci@example.com)
  Ortak şifre: DEMO_PASSWORD (aşağıda). Yalnızca demo hesaplarıdır.
- demo_aktif:   iki tarafça imzalı aktif sözleşme + ödeme geçmişi
- demo_imza:    kiracının imzasını bekleyen sözleşme (canlı imza için)
- demo_taslak:  ev sahibinin taslağı

Betik tekrar çalıştırılabilir: hesaplar varsa giriş yapılır, belgeler zaten
varsa atlanır. Demoyu sıfırlamak için Firebase Console'dan `contracts`
altındaki demo_* belgelerini (ve alt koleksiyonlarını) silip yeniden
çalıştırın.
"""
import base64
import json
import random
import re
import sys
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone
from pathlib import Path

# Windows konsolunda Türkçe karakterler ve işaretler düzgün görünsün.
sys.stdout.reconfigure(encoding="utf-8")

ROOT = Path(__file__).resolve().parents[2]
OPTIONS = (ROOT / "lib" / "firebase_options.dart").read_text(encoding="utf-8")
WEB = OPTIONS[OPTIONS.index("FirebaseOptions web"):]
API_KEY = re.search(r"apiKey: '([^']+)'", WEB).group(1)
PROJECT = re.search(r"projectId: '([^']+)'", WEB).group(1)

AUTH = "https://identitytoolkit.googleapis.com/v1/accounts"
DOC_NAME = f"projects/{PROJECT}/databases/(default)/documents"
DOCS = f"https://firestore.googleapis.com/v1/{DOC_NAME}"
DEMO_PASSWORD = "Demo2026!"
ISTANBUL = timezone(timedelta(hours=3))

# Örnek imza / dekont görseli (küçük PNG).
PNG_B64 = (
    "iVBORw0KGgoAAAANSUhEUgAAASwAAABkCAYAAAA8AQ3AAAACD0lEQVR42u3dy5EC"
    "MQxFUfbEMaGQf0iwmjUUxm096ZwqthTjti7d/OZ2AwAAAAAAAAAAAAAAAAAAAAAA"
    "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGOD+93j+36wGUDZQ725WCygfKuEC4kIl"
    "XPvW20rt38tWrMkBXt0cVvb3TwpWcd8TrTVuHKqd92WgDNWJNbW+YQe98v12HCqX"
    "jXsj5epArJxtLQ5W1ftOD5WpFitnW0VDPWF4BYojAZmw2U4OVbehFiqOh6Pzxqsy"
    "WMlDLlKUC0a3jVh1uJIGX6goH4rOly0pMRAqYobLY5pzplgtDEJFbBi6vM6SfEZ4"
    "xd/gIwm0CULK5p3yDtzODw+LFC3OXhJfC+q4R3Z9n1SoaHWpVTkKkz9D5rt5TQ6q"
    "YPWPw9ShEynBEquwaBm87wOmFEIwJlano2EIES2PLSJaQoVLQ7Eqf9bjrApnWR7T"
    "Za+jVLpPEK3hsfo0Mr/49U47G9ESq8vD5Z0tKBYLQ7ceLrsY0RKr0uGyazEsfm4Y"
    "EC2xAgJDIlZARFDECoiIllgBEdESKyAiWmIFHI3WytdHrChwJFo+6Ai0C5eVA8qH"
    "y0oBpeNlRQAAAIAFV/1TVO98A1HhEToQITcxMwxWaGaIpqyPXTh4aKyl6KQdDwUw"
    "ZJ7VBQgMrtdRAHETICA9dI4QAAAAAAAAAAAAAAAAAAAAfOgFkgDZ5VQdEy4AAAAA"
    "SUVORK5CYII="
)
IMAGE = f"data:image/png;base64,{PNG_B64}"


# ------------------------------------------------------------------ HTTP
def http(method, url, body=None, token=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(req) as resp:
            raw = resp.read().decode()
            return resp.status, json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw}


def step(name, status, body=None, ok=(200,)):
    if status in ok:
        print(f"  ✓ {name}")
    else:
        print(f"  ✗ {name}: {status} {str(body)[:300]}")
        sys.exit(1)


# ------------------------------------------------------------------ değerler
def s(v): return {"stringValue": v}
def d(v): return {"doubleValue": float(v)}
def i(v): return {"integerValue": str(v)}
def arr(vals): return {"arrayValue": {"values": vals}} if vals else {"arrayValue": {}}
NULL = {"nullValue": None}


def local_day(y, m, day):
    """Uygulamanın yazdığı gibi: İstanbul saatiyle gece yarısı."""
    dt = datetime(y, m, day, tzinfo=ISTANBUL).astimezone(timezone.utc)
    return {"timestampValue": dt.strftime("%Y-%m-%dT%H:%M:%SZ")}


def ts_now():
    return {"timestampValue": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")}


def write(path, fields, mask=None, server_times=()):
    w = {"update": {"name": f"{DOC_NAME}/{path}", "fields": fields}}
    if mask is not None:
        w["updateMask"] = {"fieldPaths": mask}
    if server_times:
        w["updateTransforms"] = [
            {"fieldPath": f, "setToServerValue": "REQUEST_TIME"} for f in server_times
        ]
    return w


def commit(token, writes):
    return http("POST", f"{DOCS}:commit", {"writes": writes}, token)


def exists(token, path):
    st, _ = http("GET", f"{DOCS}/{path}", token=token)
    return st == 200


def valid_tc(seed):
    rnd = random.Random(seed)
    first9 = str(rnd.randint(1, 9)) + "".join(str(rnd.randint(0, 9)) for _ in range(8))
    dg = [int(c) for c in first9]
    d10 = ((sum(dg[0:9:2]) * 7) - sum(dg[1:8:2])) % 10
    return first9 + str(d10) + str((sum(dg) + d10) % 10)


# ------------------------------------------------------------------ hesaplar
class Account:
    def __init__(self, email, name, phone, roles, tc_seed):
        self.email, self.name, self.phone, self.roles = email, name, phone, roles
        st, b = http("POST", f"{AUTH}:signInWithPassword?key={API_KEY}",
                     {"email": email, "password": DEMO_PASSWORD, "returnSecureToken": True})
        if st == 200:
            self.token, self.uid = b["idToken"], b["localId"]
            st, prof = http("GET", f"{DOCS}/users/{self.uid}", token=self.token)
            if st == 200:
                print(f"  • Hesap zaten var, giriş yapıldı: {email}")
                self.tc = prof["fields"]["tcNo"]["stringValue"]
                return
            # Hesap var ama profil yazılamamış (yarım kayıt): tamamla.
            print(f"  • Hesap var, profili tamamlanıyor: {email}")
        else:
            st, b = http("POST", f"{AUTH}:signUp?key={API_KEY}",
                         {"email": email, "password": DEMO_PASSWORD,
                          "returnSecureToken": True})
            step(f"Hesap oluşturuldu: {email}", st, b)
            self.token, self.uid = b["idToken"], b["localId"]
        self.tc = valid_tc(tc_seed)
        st, b = commit(self.token, [
            write(f"users/{self.uid}", {
                "fullName": s(name), "email": s(email), "tcNo": s(self.tc), "phone": s(phone),
                "roles": arr([s(r) for r in roles]), "createdAt": ts_now()}),
            write(f"tcIndex/{self.tc}", {"uid": s(self.uid)}),
        ])
        step(f"Profil ve TC kaydı: {name}", st, b)


def contract_fields(landlord, tenant_email, *, address, rent, deposit, pay_day,
                    start, end, status, inventory, terms, dask=None):
    return {
        "landlordId": s(landlord.uid), "tenantId": NULL, "tenantEmail": s(tenant_email),
        "propertyAddress": s(address), "propertyType": s("apartment"),
        "daskPolicyNo": s(dask) if dask else NULL,
        "monthlyRent": d(rent), "yearlyRent": d(rent * 12), "depositAmount": d(deposit),
        "landlordIban": s("TR330006100519786457841326"), "paymentMethod": s("bankTransfer"),
        "paymentDay": i(pay_day), "startDate": local_day(*start), "endDate": local_day(*end),
        "inventoryList": arr([s(x) for x in inventory]),
        "specialTerms": arr([s(x) for x in terms]),
        "status": s(status), "landlordSignUrl": NULL, "tenantSignUrl": NULL,
        "tenantSignedAt": NULL, "landlordSignedAt": NULL,
        "landlordName": s(landlord.name), "landlordTcNo": s(landlord.tc),
        "landlordPhone": s(landlord.phone),
        "tenantName": NULL, "tenantTcNo": NULL, "tenantPhone": NULL,
        "tenantObjection": NULL, "objectedAt": NULL, "createdAt": ts_now(),
    }


def sign_as_tenant(tenant, cid):
    return commit(tenant.token, [write(
        f"contracts/{cid}",
        {"tenantSignUrl": s(IMAGE), "tenantId": s(tenant.uid), "tenantName": s(tenant.name),
         "tenantTcNo": s(tenant.tc), "tenantPhone": s(tenant.phone)},
        mask=["tenantSignUrl", "tenantId", "tenantName", "tenantTcNo", "tenantPhone"],
        server_times=("tenantSignedAt",))])


def sign_as_landlord(landlord, cid):
    return commit(landlord.token, [write(
        f"contracts/{cid}", {"landlordSignUrl": s(IMAGE), "status": s("active")},
        mask=["landlordSignUrl", "status"], server_times=("landlordSignedAt",))])


# ------------------------------------------------------------------ ödemeler
RENT = 22500.0
PAY_DAY = 5
START = (2026, 9, 1)


def month_fields(year, month, status, receipt_id):
    return {"dueDate": local_day(year, month, PAY_DAY), "amount": d(RENT),
            "status": s(status), "receiptId": s(receipt_id) if receipt_id else NULL,
            "paidAt": NULL}


def upload_receipt(tenant, cid, rid, months, amount):
    writes = [write(f"contracts/{cid}/receipts/{rid}", {
        "amount": d(amount), "monthIds": arr([s(f"{y}-{m:02d}") for y, m in months]),
        "receiptUrl": s(IMAGE), "status": s("pending"), "receivedAmount": NULL,
        "remainingAmount": NULL, "topUpOf": NULL, "note": NULL, "reviewedAt": NULL},
        server_times=("uploadedAt",))]
    writes += [write(f"contracts/{cid}/payments/{y}-{m:02d}",
                     month_fields(y, m, "pending", rid)) for y, m in months]
    return commit(tenant.token, writes)


def review(landlord, cid, rid, months, changes, month_status, paid=False):
    writes = [write(f"contracts/{cid}/receipts/{rid}", changes,
                    mask=list(changes.keys()), server_times=("reviewedAt",))]
    writes += [write(f"contracts/{cid}/payments/{y}-{m:02d}",
                     month_fields(y, m, month_status, rid),
                     server_times=("paidAt",) if paid else ())
               for y, m in months]
    return commit(landlord.token, writes)


# =================================================================== ÇALIŞTIR
def main():
    print(f"Firebase projesi: {PROJECT}\n\n1) Hesaplar")
    selin = Account("demo.evsahibi@example.com", "Selin Arslan", "+90 532 410 20 30",
                    ["landlord"], "selin")
    can = Account("demo.kiraci@example.com", "Can Öztürk", "+90 541 220 33 44",
                  ["tenant"], "can")

    print("\n2) Aktif sözleşme (demo_aktif)")
    if exists(selin.token, "contracts/demo_aktif"):
        print("  • zaten var, atlandı")
    else:
        st, b = commit(selin.token, [write("contracts/demo_aktif", contract_fields(
            selin, can.email,
            address="Caferağa Mah. Moda Cad. No: 12 D: 3, Kadıköy / İstanbul",
            rent=RENT, deposit=45000, pay_day=PAY_DAY, start=START, end=(2027, 9, 1),
            status="pending", dask="34-0021-7788123",
            inventory=["Kombi", "Ankastre fırın", "Bulaşık makinesi", "Klima"],
            terms=["Alt kiralama yapılamaz", "Aidat kiracıya aittir",
                   "Ev boyalı teslim edildi"]))])
        step("Ev sahibi sözleşmeyi oluşturup kiracıya gönderir", st, b)
        st, b = sign_as_tenant(can, "demo_aktif")
        step("Kiracı imzalar", st, b)
        st, b = sign_as_landlord(selin, "demo_aktif")
        step("Ev sahibi imzalar → aktif", st, b)

        cid = "demo_aktif"
        st, b = upload_receipt(can, cid, "dekont_eylul", [(2026, 9)], RENT)
        step("Eylül dekontu yüklenir", st, b)
        st, b = review(selin, cid, "dekont_eylul", [(2026, 9)],
                       {"status": s("confirmed")}, "paid", paid=True)
        step("Eylül onaylanır", st, b)
        st, b = upload_receipt(can, cid, "dekont_ekim", [(2026, 10)], RENT)
        step("Ekim dekontu yüklenir", st, b)
        st, b = review(selin, cid, "dekont_ekim", [(2026, 10)],
                       {"status": s("short"), "receivedAmount": d(20000),
                        "remainingAmount": d(2500),
                        "note": s("Hesabıma 20.000 ₺ geçti, 2.500 ₺ eksik.")}, "short")
        step("Ekim eksik ödeme (20.000 geldi, 2.500 kaldı)", st, b)
        st, b = upload_receipt(can, cid, "dekont_kasim", [(2026, 11)], RENT)
        step("Kasım dekontu yüklenir (onay bekliyor)", st, b)

    print("\n3) İmza bekleyen sözleşme (demo_imza)")
    if exists(selin.token, "contracts/demo_imza"):
        print("  • zaten var, atlandı")
    else:
        st, b = commit(selin.token, [write("contracts/demo_imza", contract_fields(
            selin, can.email,
            address="Altıntepe Mah. Bağdat Cad. No: 200 D: 8, Maltepe / İstanbul",
            rent=28000, deposit=56000, pay_day=1, start=(2027, 1, 1), end=(2028, 1, 1),
            status="pending",
            inventory=["Kombi", "Buzdolabı"],
            terms=["Alt kiralama yapılamaz", "Evcil hayvan izni"]))])
        step("Ev sahibi sözleşmeyi kiracıya gönderir (imza bekliyor)", st, b)

    print("\n4) Taslak (demo_taslak)")
    if exists(selin.token, "contracts/demo_taslak"):
        print("  • zaten var, atlandı")
    else:
        st, b = commit(selin.token, [write("contracts/demo_taslak", contract_fields(
            selin, "kiraci.adayi@example.com",
            address="Bostanlı Mah. Cemal Gürsel Cad. No: 210 D: 2, Karşıyaka / İzmir",
            rent=18000, deposit=36000, pay_day=10, start=(2027, 2, 1), end=(2028, 2, 1),
            status="draft", inventory=["Kombi"], terms=[]))])
        step("Ev sahibinin taslağı", st, b)

    print(f"\nTamamlandı. Giriş: {selin.email} / {can.email} — şifre: {DEMO_PASSWORD}")


if __name__ == "__main__":
    main()
