"""Kira Asistanı — Firestore güvenlik kuralları testleri (Firebase Emulator).

Uygulamanın yaptığı yazmaların aynısını REST API ile yapar ve
`firestore.rules` dosyasının beklenen sonucu verip vermediğini kontrol eder.
Gerçek projeye hiçbir veri yazılmaz.

Çalıştırma (proje kökünden):

    firebase emulators:exec --only auth,firestore --project demo-kira-test \
        "python tool/rules_test/firestore_rules_test.py"

`emulators:exec` emülatör adreslerini ortam değişkenleriyle verir
(FIRESTORE_EMULATOR_HOST, FIREBASE_AUTH_EMULATOR_HOST, GCLOUD_PROJECT).
Test verisi gerektiğinde kuralları atlayarak hazırlanır
(`Authorization: Bearer owner`), örneğin 60 gün önce aktif olmuş bir
sözleşme (tahliye taahhütnamesinin 30 gün kuralı için).
"""
import json
import os
import random
import sys
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone

FIRESTORE = os.environ["FIRESTORE_EMULATOR_HOST"]
AUTH_HOST = os.environ["FIREBASE_AUTH_EMULATOR_HOST"]
PROJECT = os.environ.get("GCLOUD_PROJECT", "demo-kira-test")

AUTH = f"http://{AUTH_HOST}/identitytoolkit.googleapis.com/v1/accounts"
DOC_NAME = f"projects/{PROJECT}/databases/(default)/documents"
DOCS = f"http://{FIRESTORE}/v1/{DOC_NAME}"
OWNER = "owner"  # Emülatörde kuralları atlayan yönetici kimliği.

NOW = datetime.now(timezone.utc)
results = []


# ---------------------------------------------------------------- HTTP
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


def check(name, ok, detail=""):
    results.append((name, ok))
    print(("GECTI  | " if ok else "KALDI  | ") + name +
          ("" if ok else f"  ({str(detail)[:300]})"))


def allowed(name, status, body=None):
    check(name, status == 200, body)


def denied(name, status, body=None):
    check(name, status == 403, body)


# ---------------------------------------------------------------- değerler
def s(v): return {"stringValue": v}
def d(v): return {"doubleValue": v}
def i(v): return {"integerValue": str(v)}
def ts(dt): return {"timestampValue": dt.strftime("%Y-%m-%dT%H:%M:%S.%fZ")}
def arr(vals): return {"arrayValue": {"values": vals}} if vals else {"arrayValue": {}}
NULL = {"nullValue": None}

SIGNATURE = s("data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")


def valid_tc():
    while True:
        first9 = str(random.randint(1, 9)) + "".join(str(random.randint(0, 9)) for _ in range(8))
        dg = [int(c) for c in first9]
        d10 = ((sum(dg[0:9:2]) * 7) - sum(dg[1:8:2])) % 10
        return first9 + str(d10) + str((sum(dg) + d10) % 10)


# ---------------------------------------------------------------- yazma
def commit(token, path, fields, mask=None, server_times=(), exists=None):
    """Tek belge yazar. [server_times] alanları sunucu saatiyle
    (FieldValue.serverTimestamp() karşılığı) doldurulur."""
    write = {"update": {"name": f"{DOC_NAME}/{path}", "fields": fields}}
    if mask is not None:
        write["updateMask"] = {"fieldPaths": mask}
    if server_times:
        write["updateTransforms"] = [
            {"fieldPath": f, "setToServerValue": "REQUEST_TIME"} for f in server_times
        ]
    if exists is not None:
        write["currentDocument"] = {"exists": exists}
    return http("POST", f"{DOCS}:commit", {"writes": [write]}, token)


def seed(path, fields):
    st, body = commit(OWNER, path, fields)
    assert st == 200, body


def get(token, path):
    return http("GET", f"{DOCS}/{path}", token=token)


def field(body, name):
    return body.get("fields", {}).get(name)


# ---------------------------------------------------------------- kullanıcılar
class User:
    def __init__(self, label, roles):
        self.email = f"{label}.{random.randint(10**6, 10**7)}@example.com"
        st, body = http("POST", f"{AUTH}:signUp?key=fake",
                        {"email": self.email, "password": "Test123!", "returnSecureToken": True})
        assert st == 200, body
        self.token, self.uid = body["idToken"], body["localId"]
        self.tc = valid_tc()
        self.name = f"Test {label.title()}"
        self.phone = "+90 532 000 00 00"
        writes = [
            {"update": {"name": f"{DOC_NAME}/users/{self.uid}", "fields": {
                "fullName": s(self.name), "email": s(self.email), "tcNo": s(self.tc),
                "phone": s(self.phone), "roles": arr([s(r) for r in roles]),
                "createdAt": ts(NOW)}}},
            {"update": {"name": f"{DOC_NAME}/tcIndex/{self.tc}", "fields": {"uid": s(self.uid)}}},
        ]
        st, body = http("POST", f"{DOCS}:commit", {"writes": writes}, self.token)
        assert st == 200, body


def contract_fields(landlord, tenant_email, status="pending", rent=20000.0, deposit=60000.0,
                    start=None, end=None):
    start = start or datetime(2027, 1, 1, tzinfo=timezone.utc)
    end = end or start + timedelta(days=365)
    return {
        "landlordId": s(landlord.uid), "tenantId": NULL, "tenantEmail": s(tenant_email),
        "propertyAddress": s("Test Mah. Kural Sok. No:1 Kadıköy/İstanbul"),
        "propertyType": s("apartment"), "daskPolicyNo": NULL,
        "monthlyRent": d(rent), "yearlyRent": d(rent * 12), "depositAmount": d(deposit),
        "landlordIban": s("TR330006100519786457841326"), "paymentMethod": s("bankTransfer"),
        "paymentDay": i(5), "startDate": ts(start), "endDate": ts(end),
        "inventoryList": arr([s("Kombi")]), "specialTerms": arr([s("Alt kiralama yapılamaz")]),
        "status": s(status), "landlordSignUrl": NULL, "tenantSignUrl": NULL,
        "tenantSignedAt": NULL, "landlordSignedAt": NULL,
        "landlordName": s(landlord.name), "landlordTcNo": s(landlord.tc),
        "landlordPhone": s(landlord.phone),
        "tenantName": NULL, "tenantTcNo": NULL, "tenantPhone": NULL,
        "tenantObjection": NULL, "objectedAt": NULL, "createdAt": ts(NOW),
    }


def new_contract(landlord, tenant_email, **kw):
    cid = f"c{random.randint(10**8, 10**9)}"
    st, body = commit(landlord.token, f"contracts/{cid}", contract_fields(landlord, tenant_email, **kw))
    assert st == 200, body
    return cid


def tenant_sign_fields(tenant, signature=SIGNATURE):
    return {"tenantSignUrl": signature, "tenantId": s(tenant.uid),
            "tenantName": s(tenant.name), "tenantTcNo": s(tenant.tc),
            "tenantPhone": s(tenant.phone)}


TENANT_SIGN_MASK = ["tenantSignUrl", "tenantId", "tenantName", "tenantTcNo", "tenantPhone"]


def tenant_sign(tenant, cid, extra=None, mask_extra=(), server=("tenantSignedAt",)):
    fields = {**tenant_sign_fields(tenant), **(extra or {})}
    return commit(tenant.token, f"contracts/{cid}", fields,
                  mask=TENANT_SIGN_MASK + list(mask_extra), server_times=server)


def landlord_sign(landlord, cid, extra=None, mask_extra=()):
    fields = {"landlordSignUrl": SIGNATURE, "status": s("active"), **(extra or {})}
    return commit(landlord.token, f"contracts/{cid}", fields,
                  mask=["landlordSignUrl", "status"] + list(mask_extra),
                  server_times=("landlordSignedAt",))


# =================================================================== TESTLER
L = User("evsahibi", ["landlord", "tenant"])
T = User("kiraci", ["tenant"])
X = User("baskasi", ["tenant", "landlord"])

print("\n== 1. Sözleşme oluşturma ve ev sahibi bilgileri ==")
st, b = commit(L.token, "contracts/k1", contract_fields(L, T.email))
allowed("Ev sahibi, profil bilgileriyle sözleşme oluşturur", st, b)
f = contract_fields(L, T.email)
f["landlordName"] = s("Sahte İsim")
st, b = commit(L.token, "contracts/k2", f)
denied("Profille uyuşmayan ev sahibi adı REDDEDİLİR", st, b)
f = contract_fields(L, T.email)
f["landlordTcNo"] = s(X.tc)
st, b = commit(L.token, "contracts/k3", f)
denied("Başkasının TC'si ev sahibi TC'si olarak yazılamaz", st, b)
f = contract_fields(L, T.email)
f["tenantSignUrl"] = SIGNATURE
st, b = commit(L.token, "contracts/k4", f)
denied("Oluştururken kiracı imzası yazılamaz", st, b)
f = contract_fields(L, T.email)
f["tenantObjection"] = s("Sahte itiraz notu yazılıyor.")
st, b = commit(L.token, "contracts/k5", f)
denied("Oluştururken itiraz notu yazılamaz", st, b)

print("\n== 2. Kiracı itirazı ==")
c = new_contract(L, T.email)
st, b = commit(T.token, f"contracts/{c}", {"status": s("draft"), "tenantObjection": s("Kısa")},
               mask=["status", "tenantObjection"], server_times=("objectedAt",))
denied("10 karakterden kısa itiraz REDDEDİLİR", st, b)
st, b = commit(T.token, f"contracts/{c}",
               {"status": s("draft"), "tenantObjection": s("Depozito çok yüksek yazılmış."),
                "objectedAt": ts(NOW - timedelta(days=3))},
               mask=["status", "tenantObjection", "objectedAt"])
denied("İtiraz zamanı istemci saatiyle yazılamaz", st, b)
st, b = commit(X.token, f"contracts/{c}",
               {"status": s("draft"), "tenantObjection": s("Ben kiracı değilim ama itiraz.")},
               mask=["status", "tenantObjection"], server_times=("objectedAt",))
denied("Kiracı olmayan itiraz EDEMEZ", st, b)
st, b = commit(T.token, f"contracts/{c}",
               {"status": s("draft"), "tenantObjection": s("Depozito çok yüksek yazılmış."),
                "monthlyRent": d(10000.0)},
               mask=["status", "tenantObjection", "monthlyRent"], server_times=("objectedAt",))
denied("İtirazla birlikte madde DEĞİŞTİRİLEMEZ", st, b)
st, b = commit(T.token, f"contracts/{c}",
               {"status": s("draft"), "tenantObjection": s("Depozito çok yüksek yazılmış.")},
               mask=["status", "tenantObjection"], server_times=("objectedAt",))
allowed("Kiracı itiraz eder, sözleşme taslağa döner", st, b)
st, _ = get(T.token, f"contracts/{c}")
denied("İtiraz edilen taslağı kiracı artık GÖREMEZ", st)
st, b = get(L.token, f"contracts/{c}")
allowed("Ev sahibi itiraz notunu görür", st, b)
check("İtiraz notu kayıtlı", field(b, "tenantObjection") == s("Depozito çok yüksek yazılmış."), b)

print("\n== 3. İtirazdan sonra düzenleme ve yeniden gönderme ==")
f = contract_fields(L, T.email, status="draft", deposit=40000.0)
f["tenantObjection"] = s("Ev sahibi notu değiştiriyor.")
f["objectedAt"] = field(b, "objectedAt")
st, b2 = commit(L.token, f"contracts/{c}", f)
denied("Ev sahibi itiraz notunu DEĞİŞTİREMEZ", st, b2)
f = contract_fields(L, T.email, status="draft", deposit=40000.0)
f["tenantObjection"] = field(b, "tenantObjection")
f["objectedAt"] = field(b, "objectedAt")
st, b2 = commit(L.token, f"contracts/{c}", f)
allowed("Ev sahibi taslağı düzeltir (not korunur)", st, b2)
f = contract_fields(L, T.email, status="pending", deposit=40000.0)
f["tenantObjection"] = field(b, "tenantObjection")
f["objectedAt"] = field(b, "objectedAt")
st, b2 = commit(L.token, f"contracts/{c}", f)
denied("İtiraz notu temizlenmeden yeniden GÖNDERİLEMEZ", st, b2)
f = contract_fields(L, T.email, status="pending", deposit=40000.0)
st, b2 = commit(L.token, f"contracts/{c}", f)
allowed("Ev sahibi notu temizleyip yeniden gönderir", st, b2)

print("\n== 4. Geri çekme ==")
st, b = commit(L.token, f"contracts/{c}", {"status": s("draft")}, mask=["status"])
allowed("Kiracı imzalamadıysa ev sahibi geri çeker", st, b)
st, b = commit(L.token, f"contracts/{c}", contract_fields(L, T.email, status="pending", deposit=40000.0))
allowed("Taslak yeniden gönderilir", st, b)

print("\n== 5. Kiracı imzası (imza sırası 1) ==")
st, b = landlord_sign(L, c)
denied("Kiracıdan önce ev sahibi İMZALAYAMAZ", st, b)
st, b = tenant_sign(L, c)
denied("Ev sahibi kendi sözleşmesini kiracı olarak İMZALAYAMAZ", st, b)
st, b = tenant_sign(X, c)
denied("Başka kullanıcı kiracı yerine İMZALAYAMAZ", st, b)
st, b = commit(T.token, f"contracts/{c}", {**tenant_sign_fields(T), "tenantName": s("Sahte Ad")},
               mask=TENANT_SIGN_MASK, server_times=("tenantSignedAt",))
denied("Profille uyuşmayan kiracı adı REDDEDİLİR", st, b)
st, b = tenant_sign(T, c, extra={"monthlyRent": d(5000.0)}, mask_extra=["monthlyRent"])
denied("İmzayla birlikte kira bedeli DEĞİŞTİRİLEMEZ", st, b)
st, b = commit(T.token, f"contracts/{c}",
               {**tenant_sign_fields(T), "tenantSignedAt": ts(NOW - timedelta(days=30))},
               mask=TENANT_SIGN_MASK + ["tenantSignedAt"])
denied("İmza tarihi istemci saatiyle (geriye dönük) yazılamaz", st, b)
st, b = commit(T.token, f"contracts/{c}",
               {**tenant_sign_fields(T), "tenantSignUrl": s("https://example.com/imza.png")},
               mask=TENANT_SIGN_MASK, server_times=("tenantSignedAt",))
denied("data: PNG olmayan imza adresi REDDEDİLİR", st, b)
st, b = commit(T.token, f"contracts/{c}",
               {**tenant_sign_fields(T), "tenantSignUrl": s("data:image/png;base64," + "A" * 70000)},
               mask=TENANT_SIGN_MASK, server_times=("tenantSignedAt",))
denied("50 KB'tan büyük imza REDDEDİLİR", st, b)
st, b = tenant_sign(T, c)
allowed("Kiracı imzalar (yalnızca imza alanları, sunucu saati)", st, b)

print("\n== 6. Kiracı imzaladıktan sonra kilit ==")
st, b = commit(L.token, f"contracts/{c}", contract_fields(L, T.email, status="pending", rent=30000.0))
denied("Ev sahibi maddeleri DEĞİŞTİREMEZ", st, b)
st, b = commit(L.token, f"contracts/{c}", {"status": s("draft")}, mask=["status"])
denied("Kiracı imzaladıktan sonra GERİ ÇEKİLEMEZ", st, b)
st, b = commit(T.token, f"contracts/{c}",
               {"status": s("draft"), "tenantObjection": s("İmzaladım ama itiraz ediyorum.")},
               mask=["status", "tenantObjection"], server_times=("objectedAt",))
denied("Kiracı imzaladıktan sonra İTİRAZ EDEMEZ", st, b)
st, b = tenant_sign(T, c)
denied("Kiracı ikinci kez İMZALAYAMAZ", st, b)
st, b = landlord_sign(L, c, extra={"depositAmount": d(1000.0)}, mask_extra=["depositAmount"])
denied("Ev sahibi imzayla birlikte depozito DEĞİŞTİREMEZ", st, b)
st, b = landlord_sign(X, c)
denied("Başkası ev sahibi yerine İMZALAYAMAZ", st, b)

print("\n== 7. Ev sahibi imzası (imza sırası 2) ve aktif kilit ==")
st, b = landlord_sign(L, c)
allowed("Ev sahibi imzalar, sözleşme aktif olur", st, b)
st, b = commit(L.token, f"contracts/{c}", contract_fields(L, T.email, status="active", rent=30000.0))
denied("Aktif sözleşme DÜZENLENEMEZ", st, b)
st, b = commit(L.token, f"contracts/{c}", {"status": s("draft")}, mask=["status"])
denied("Aktif sözleşme taslağa DÖNDÜRÜLEMEZ", st, b)
st, b = http("DELETE", f"{DOCS}/contracts/{c}", token=L.token)
denied("Sözleşme SİLİNEMEZ", st, b)
st, b = get(T.token, f"contracts/{c}")
allowed("Kiracı aktif sözleşmeyi görür", st, b)

# ------------------------------------------------------------------ taahhütname
def eviction_fields(cid, eviction_date, created=None):
    return {
        "contractId": s(cid), "status": s("requested"), "evictionDate": ts(eviction_date),
        "landlordSignUrl": SIGNATURE,
        "commitmentDate": NULL, "tenantSignUrl": NULL, "objection": NULL, "objectedAt": NULL,
        **({"createdAt": created} if created else {}),
    }


def request_eviction(user, cid, eviction_date=None, extra=None, keep_created=None):
    fields = {**eviction_fields(cid, eviction_date or NOW + timedelta(days=200), keep_created),
              **(extra or {})}
    times = ["requestedAt", "landlordSignedAt"] + ([] if keep_created else ["createdAt"])
    return commit(user.token, f"eviction_commitments/{cid}", fields, server_times=times)


def seed_active(landlord, tenant, days_ago):
    """Kuralları atlayarak [days_ago] gün önce aktif olmuş sözleşme."""
    cid = f"a{random.randint(10**8, 10**9)}"
    start = NOW - timedelta(days=days_ago)
    f = contract_fields(landlord, tenant.email, status="active", start=start,
                        end=start + timedelta(days=365))
    f.update({"tenantId": s(tenant.uid), "tenantSignUrl": SIGNATURE, "landlordSignUrl": SIGNATURE,
              "tenantSignedAt": ts(start), "landlordSignedAt": ts(start),
              "tenantName": s(tenant.name), "tenantTcNo": s(tenant.tc), "tenantPhone": s(tenant.phone)})
    seed(f"contracts/{cid}", f)
    return cid


print("\n== 8. Taahhütname talebi (ev sahibi) ==")
fresh = seed_active(L, T, days_ago=10)
st, b = request_eviction(L, fresh)
denied("30 gün dolmadan talep AÇILAMAZ", st, b)
e = seed_active(L, T, days_ago=60)
st, b = request_eviction(T, e)
denied("Kiracı talep AÇAMAZ", st, b)
st, b = request_eviction(L, e, eviction_date=NOW - timedelta(days=1))
denied("Geçmiş tahliye tarihiyle talep AÇILAMAZ", st, b)
st, b = request_eviction(L, e, extra={"landlordSignUrl": NULL})
denied("Ev sahibi imzası olmadan talep AÇILAMAZ", st, b)
st, b = request_eviction(L, e, extra={"tenantSignUrl": SIGNATURE})
denied("Talepte kiracı imzası yazılamaz", st, b)
st, b = request_eviction(L, e)
allowed("Ev sahibi imzalayıp talep açar (30 gün sonra)", st, b)
st, b = request_eviction(L, e)
denied("Bekleyen talep varken yenisi AÇILAMAZ", st, b)
st, _ = get(X.token, f"eviction_commitments/{e}")
denied("Sözleşmenin tarafı olmayan taahhütnameyi GÖREMEZ", st)
st, _ = get(T.token, f"eviction_commitments/{e}")
allowed("Kiracı talebi görür", st)

print("\n== 9. Kiracı itirazı ve yeniden gönderme ==")
st, b = commit(T.token, f"eviction_commitments/{e}", {"status": s("objected"), "objection": s("Erken")},
               mask=["status", "objection"], server_times=("objectedAt",))
denied("Kısa itiraz REDDEDİLİR", st, b)
st, b = commit(X.token, f"eviction_commitments/{e}",
               {"status": s("objected"), "objection": s("Kiracı değilim ama itiraz.")},
               mask=["status", "objection"], server_times=("objectedAt",))
denied("Kiracı olmayan itiraz EDEMEZ", st, b)
st, b = commit(T.token, f"eviction_commitments/{e}",
               {"status": s("objected"), "objection": s("Tahliye tarihi çok erken.")},
               mask=["status", "objection"], server_times=("objectedAt",))
allowed("Kiracı itiraz eder", st, b)
st, b = get(L.token, f"eviction_commitments/{e}")
created = field(b, "createdAt")
st, b = request_eviction(L, e, keep_created=ts(NOW))
denied("Yeniden gönderirken ilk oluşturulma zamanı DEĞİŞTİRİLEMEZ", st, b)
st, b = request_eviction(L, e, eviction_date=NOW + timedelta(days=300), keep_created=created)
allowed("Ev sahibi tarihi düzeltip yeniden imzalayarak gönderir", st, b)
st, b = get(L.token, f"eviction_commitments/{e}")
check("Yeniden gönderimde itiraz notu temizlendi", field(b, "objection") == NULL, b)

print("\n== 10. Kiracı imzası ve kilit ==")
st, b = commit(T.token, f"eviction_commitments/{e}",
               {"status": s("signed"), "tenantSignUrl": SIGNATURE,
                "evictionDate": ts(NOW + timedelta(days=500))},
               mask=["status", "tenantSignUrl", "evictionDate"], server_times=("commitmentDate",))
denied("Kiracı imzalarken tahliye tarihini DEĞİŞTİREMEZ", st, b)
st, b = commit(T.token, f"eviction_commitments/{e}",
               {"status": s("signed"), "tenantSignUrl": SIGNATURE,
                "commitmentDate": ts(NOW - timedelta(days=40))},
               mask=["status", "tenantSignUrl", "commitmentDate"])
denied("Taahhüt tarihi istemci saatiyle (geriye dönük) yazılamaz", st, b)
st, b = commit(L.token, f"eviction_commitments/{e}",
               {"status": s("signed"), "tenantSignUrl": SIGNATURE},
               mask=["status", "tenantSignUrl"], server_times=("commitmentDate",))
denied("Ev sahibi kiracı yerine İMZALAYAMAZ", st, b)
st, b = commit(T.token, f"eviction_commitments/{e}",
               {"status": s("signed"), "tenantSignUrl": SIGNATURE},
               mask=["status", "tenantSignUrl"], server_times=("commitmentDate",))
allowed("Kiracı imzalar (taahhüt tarihi = sunucu saati)", st, b)
st, b = commit(L.token, f"eviction_commitments/{e}", {"status": s("cancelled")}, mask=["status"])
denied("İmzalanmış taahhüt İPTAL EDİLEMEZ", st, b)
st, b = request_eviction(L, e, keep_created=created)
denied("İmzalanmış taahhüdün yerine yeni talep AÇILAMAZ", st, b)
st, b = http("DELETE", f"{DOCS}/eviction_commitments/{e}", token=L.token)
denied("Taahhütname SİLİNEMEZ", st, b)

print("\n== 11. İptal ve yeni talep ==")
e2 = seed_active(L, T, days_ago=45)
st, b = request_eviction(L, e2)
allowed("Talep açılır", st, b)
st, b = commit(T.token, f"eviction_commitments/{e2}", {"status": s("cancelled")}, mask=["status"])
denied("Kiracı talebi İPTAL EDEMEZ", st, b)
st, b = commit(L.token, f"eviction_commitments/{e2}", {"status": s("cancelled")}, mask=["status"])
allowed("Ev sahibi imzalanmamış talebi iptal eder", st, b)
st, b = commit(T.token, f"eviction_commitments/{e2}",
               {"status": s("signed"), "tenantSignUrl": SIGNATURE},
               mask=["status", "tenantSignUrl"], server_times=("commitmentDate",))
denied("İptal edilen talep İMZALANAMAZ", st, b)
st, b = request_eviction(L, e2)
allowed("İptalden sonra yeni talep açılır", st, b)

print("\n== 12. Liste sorguları (uygulamadaki sorguların aynısı) ==")
def query(token, filters):
    where = (filters[0] if len(filters) == 1
             else {"compositeFilter": {"op": "AND", "filters": filters}})
    q = {"structuredQuery": {"from": [{"collectionId": "contracts"}], "where": where}}
    return http("POST", f"{DOCS}:runQuery", q, token)


def eq(fieldname, value):
    return {"fieldFilter": {"field": {"fieldPath": fieldname}, "op": "EQUAL", "value": value}}


draft_id = new_contract(L, T.email, status="draft")
tenant_filter = [eq("tenantEmail", s(T.email)),
                 {"fieldFilter": {"field": {"fieldPath": "status"}, "op": "IN",
                                  "value": arr([s("pending"), s("active"), s("expired")])}}]
st, b = query(T.token, tenant_filter)
ids = [r["document"]["name"].split("/")[-1] for r in b if "document" in r] if st == 200 else []
allowed("Kiracı sorgusu (durum filtreli) çalışır", st, b)
check("Kiracı sorgusunda taslak YOK", draft_id not in ids and c in ids, ids)
st, b = query(T.token, [eq("tenantEmail", s(T.email))])
denied("Durum filtresi olmayan kiracı sorgusu REDDEDİLİR", st, b)
st, b = query(L.token, [eq("landlordId", s(L.uid))])
allowed("Ev sahibi kendi sözleşmelerini listeler", st, b)
st, b = query(T.token, [eq("landlordId", s(L.uid))])
denied("Kiracı ev sahibinin tüm sözleşmelerini LİSTELEYEMEZ", st, b)

# ------------------------------------------------------------------ ödemeler
def commit_many(token, writes):
    """Birden çok belgeyi tek işlemde (batch) yazar.
    writes: (path, fields, server_times, mask) dörtlüleri."""
    out = []
    for path, fields, server_times, mask in writes:
        w = {"update": {"name": f"{DOC_NAME}/{path}", "fields": fields}}
        if mask is not None:
            w["updateMask"] = {"fieldPaths": mask}
        if server_times:
            w["updateTransforms"] = [
                {"fieldPath": f, "setToServerValue": "REQUEST_TIME"} for f in server_times
            ]
        out.append(w)
    return http("POST", f"{DOCS}:commit", {"writes": out}, token)


RENT = 20000.0
JPEG = s("data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDA==")


def month_fields(cid_start, idx, status, receipt_id=None):
    return {
        "dueDate": ts(cid_start + timedelta(days=5 + 31 * idx)),
        "amount": d(RENT), "status": s(status),
        "receiptId": s(receipt_id) if receipt_id else NULL, "paidAt": NULL,
    }


def receipt_fields(amount, months, top_up_of=None, url=JPEG):
    return {
        "amount": d(amount), "monthIds": arr([s(m) for m in months]), "receiptUrl": url,
        "status": s("pending"), "receivedAmount": NULL, "remainingAmount": NULL,
        "topUpOf": s(top_up_of) if top_up_of else NULL, "note": NULL, "reviewedAt": NULL,
    }


def upload(user, cid, start, rid, months, amount=None, top_up_of=None, url=JPEG):
    """Kiracı dekont yükler: dekont + kapsadığı aylar aynı işlemde."""
    base = f"contracts/{cid}"
    writes = [(f"{base}/receipts/{rid}",
               receipt_fields(amount if amount is not None else RENT * len(months),
                              [m for m, _ in months], top_up_of, url),
               ("uploadedAt",), None)]
    writes += [(f"{base}/payments/{m}", month_fields(start, idx, "pending", rid), (), None)
               for m, idx in months]
    return commit_many(user.token, writes)


def review(user, cid, start, rid, months, receipt_changes, month_status, month_receipt,
           paid=False):
    """Ev sahibi incelemesi: dekont + aylar aynı işlemde."""
    base = f"contracts/{cid}"
    writes = [(f"{base}/receipts/{rid}", receipt_changes, ("reviewedAt",),
               list(receipt_changes.keys()))]
    for m, idx in months:
        writes.append((f"{base}/payments/{m}",
                       month_fields(start, idx, month_status, month_receipt),
                       ("paidAt",) if paid else (), None))
    return commit_many(user.token, writes)


def seed_payment_contract(days_ago=60, end_days=300):
    cid = f"p{random.randint(10**8, 10**9)}"
    start = NOW - timedelta(days=days_ago)
    f = contract_fields(L, T.email, status="active", rent=RENT, deposit=RENT,
                        start=start, end=NOW + timedelta(days=end_days))
    f.update({"tenantId": s(T.uid), "tenantSignUrl": SIGNATURE, "landlordSignUrl": SIGNATURE,
              "tenantSignedAt": ts(start), "landlordSignedAt": ts(start),
              "tenantName": s(T.name), "tenantTcNo": s(T.tc), "tenantPhone": s(T.phone)})
    seed(f"contracts/{cid}", f)
    return cid, start


print("\n== 13. Dekont yükleme (kısmi ödeme yok) ==")
pc, pstart = seed_payment_contract()
M1, M2, M3, M4 = ("2026-01", 0), ("2026-02", 1), ("2026-03", 2), ("2026-04", 3)
st, b = upload(T, pc, pstart, "r1", [M1, M2], amount=30000.0)
denied("Kiranın katı olmayan tutar (1,5 ay) REDDEDİLİR", st, b)
st, b = commit_many(T.token, [(f"contracts/{pc}/receipts/r1",
                               receipt_fields(RENT, ["2026-01"]), ("uploadedAt",), None)])
denied("Ayları güncellemeden tek başına dekont YAZILAMAZ", st, b)
st, b = commit_many(T.token, [(f"contracts/{pc}/payments/2026-01",
                               month_fields(pstart, 0, "pending", "yok"), (), None)])
denied("Dekontsuz ay 'onay bekliyor' YAPILAMAZ", st, b)
st, b = upload(L, pc, pstart, "r1", [M1])
denied("Ev sahibi dekont YÜKLEYEMEZ", st, b)
st, b = upload(X, pc, pstart, "r1", [M1])
denied("Sözleşmenin tarafı olmayan dekont YÜKLEYEMEZ", st, b)
st, b = upload(T, pc, pstart, "r1", [M1], url=s("data:image/gif;base64,R0lGODlhAQABAAAAACw="))
denied("JPEG/PNG/PDF olmayan dosya REDDEDİLİR", st, b)
st, b = upload(T, pc, pstart, "r1", [M1, M2])
allowed("Kiracı 2 aylık (40.000 ₺) dekont yükler, iki ay onay bekler", st, b)
st, b = upload(T, pc, pstart, "r1b", [M2])
denied("Onay bekleyen aya ikinci dekont YÜKLENEMEZ", st, b)
st, _ = get(X.token, f"contracts/{pc}/receipts/r1")
denied("Tarafı olmayan dekontu GÖREMEZ", st)
st, _ = get(L.token, f"contracts/{pc}/receipts/r1")
allowed("Ev sahibi dekontu görür", st)

print("\n== 14. Onay ==")
st, b = commit_many(L.token, [(f"contracts/{pc}/receipts/r1", {"status": s("confirmed")},
                               ("reviewedAt",), ["status"])])
denied("Ayları ödendi yapmadan dekont ONAYLANAMAZ", st, b)
st, b = review(T, pc, pstart, "r1", [M1, M2], {"status": s("confirmed")}, "paid", "r1", paid=True)
denied("Kiracı kendi dekontunu ONAYLAYAMAZ", st, b)
st, b = review(L, pc, pstart, "r1", [M1], {"status": s("confirmed")}, "paid", "r1", paid=True)
denied("Kapsadığı ayların hepsi ödendi yapılmadan ONAYLANAMAZ", st, b)
st, b = review(L, pc, pstart, "r1", [M1, M2], {"status": s("confirmed")}, "paid", "r1", paid=True)
allowed("Ev sahibi onaylar, iki ay aynı işlemde ödendi olur", st, b)
st, b = review(L, pc, pstart, "r1", [M1, M2],
               {"status": s("rejected"), "note": s("Sonradan reddetmek istiyorum.")},
               "unpaid", None)
denied("Onaylanmış dekont sonradan REDDEDİLEMEZ", st, b)

print("\n== 15. Eksik ödeme ve tamamlama ==")
st, b = upload(T, pc, pstart, "r2", [M3])
allowed("Kiracı Mart dekontunu yükler", st, b)
st, b = review(L, pc, pstart, "r2", [M3],
               {"status": s("short"), "receivedAmount": d(15000.0),
                "remainingAmount": d(1000.0)}, "short", "r2")
denied("Kalan tutar yanlış hesaplanmış eksik ödeme REDDEDİLİR", st, b)
st, b = review(L, pc, pstart, "r2", [M3],
               {"status": s("short"), "receivedAmount": d(RENT),
                "remainingAmount": d(0.0)}, "short", "r2")
denied("Tamamı gelmişse 'eksik ödeme' İŞARETLENEMEZ", st, b)
st, b = review(L, pc, pstart, "r2", [M3],
               {"status": s("short"), "receivedAmount": d(15000.0),
                "remainingAmount": d(5000.0), "note": s("Hesabıma 15.000 ₺ geçti.")},
               "short", "r2")
allowed("Ev sahibi eksik ödeme işaretler (15.000 geldi, 5.000 kaldı)", st, b)
st, b = upload(T, pc, pstart, "r3", [M3], amount=RENT)
denied("Eksik ayın normal dekontu YÜKLENEMEZ", st, b)
st, b = upload(T, pc, pstart, "r3", [M3], amount=4000.0, top_up_of="r2")
denied("Tamamlama tutarı kalandan farklı olamaz", st, b)
st, b = upload(T, pc, pstart, "r3", [M3], amount=5000.0, top_up_of="r2")
allowed("Kiracı tam kalanı (5.000 ₺) tamamlama dekontuyla öder", st, b)
st, b = upload(T, pc, pstart, "r3b", [M3], amount=5000.0, top_up_of="r2")
denied("İkinci tamamlama dekontu YÜKLENEMEZ", st, b)
st, b = review(L, pc, pstart, "r3", [M3], {"status": s("rejected"), "note": s("Kısa")},
               "short", "r2")
denied("Kısa ret nedeni REDDEDİLİR", st, b)
st, b = review(L, pc, pstart, "r3", [M3], {"status": s("rejected"), "note": s("Para hesaba geçmedi.")},
               "unpaid", None)
denied("Reddedilen tamamlamada ay 'ödenmedi'ye dönemez (eksik kalmalı)", st, b)
st, b = review(L, pc, pstart, "r3", [M3], {"status": s("rejected"), "note": s("Para hesaba geçmedi.")},
               "short", "r2")
allowed("Tamamlama reddedilir, ay yine eksik ödemeye döner", st, b)
st, b = upload(T, pc, pstart, "r4", [M3], amount=5000.0, top_up_of="r2")
allowed("Kiracı yeniden tamamlar", st, b)
st, b = review(L, pc, pstart, "r4", [M3], {"status": s("confirmed")}, "paid", "r4", paid=True)
allowed("Tamamlama onaylanır, Mart ödendi", st, b)

print("\n== 16. Ret ve elden ödeme ==")
st, b = upload(T, pc, pstart, "r5", [M4])
allowed("Kiracı Nisan dekontunu yükler", st, b)
st, b = review(L, pc, pstart, "r5", [M4], {"status": s("rejected"), "note": s("Hesabıma ödeme gelmedi.")},
               "unpaid", None)
allowed("Ev sahibi nedeniyle reddeder, Nisan ödenmemişe döner", st, b)
st, b = commit_many(T.token, [(f"contracts/{pc}/payments/2026-04",
                               month_fields(pstart, 3, "paid"), ("paidAt",), None)])
denied("Kiracı ayı 'ödendi' İŞARETLEYEMEZ", st, b)
st, b = commit_many(L.token, [(f"contracts/{pc}/payments/2026-04",
                               month_fields(pstart, 3, "paid"), ("paidAt",), None)])
allowed("Ev sahibi elden aldığı Nisan kirasını işaretler", st, b)
st, b = commit_many(L.token, [(f"contracts/{pc}/payments/2026-01",
                               month_fields(pstart, 0, "paid"), ("paidAt",), None)])
denied("Ödenmiş ay yeniden İŞARETLENEMEZ", st, b)
st, b = commit_many(L.token, [(f"contracts/{pc}/payments/2026-05",
                               {**month_fields(pstart, 4, "paid"), "amount": d(1.0)},
                               ("paidAt",), None)])
denied("Kira tutarından farklı ay tutarı YAZILAMAZ", st, b)
st, b = http("DELETE", f"{DOCS}/contracts/{pc}/receipts/r5", token=L.token)
denied("Dekont SİLİNEMEZ", st, b)
pending_cid = new_contract(L, T.email)
st, b = upload(T, pending_cid, NOW, "r1", [("2027-01", 0)])
denied("İmza bekleyen sözleşmede dekont YÜKLENEMEZ", st, b)

print("\n== 17. Süresi dolan sözleşme ==")
ended, _ = seed_payment_contract(days_ago=400, end_days=-1)
running, _ = seed_payment_contract()
st, b = commit(X.token, f"contracts/{ended}", {"status": s("expired")}, mask=["status"])
denied("Tarafı olmayan süresi dolmuş YAPAMAZ", st, b)
st, b = commit(L.token, f"contracts/{running}", {"status": s("expired")}, mask=["status"])
denied("Bitiş tarihi gelmeden 'expired' YAPILAMAZ", st, b)
st, b = commit(T.token, f"contracts/{ended}", {"status": s("expired"), "monthlyRent": d(1.0)},
               mask=["status", "monthlyRent"])
denied("Süresi dolarken madde DEĞİŞTİRİLEMEZ", st, b)
st, b = commit(T.token, f"contracts/{ended}", {"status": s("expired")}, mask=["status"])
allowed("Kiracı süresi dolan sözleşmeyi 'expired' yapar", st, b)
st, b = commit(L.token, f"contracts/{ended}", {"status": s("active")}, mask=["status"])
denied("Süresi dolmuş sözleşme yeniden AKTİF YAPILAMAZ", st, b)

# ------------------------------------------------------------------ özet
passed = sum(1 for _, ok in results if ok)
print(f"\nSONUÇ: {passed}/{len(results)} test geçti")
sys.exit(0 if passed == len(results) else 1)
