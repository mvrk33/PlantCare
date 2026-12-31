"""Tries the rules of the cloud database, against the emulator only.

    cd firebase
    firebase emulators:exec --only firestore --project demo-plantcare "python ../tool/cloud_rules_test.py"
"""

import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request

HOST = os.environ.get("FIRESTORE_EMULATOR_HOST", "127.0.0.1:8787")
ROOT = "projects/demo-plantcare/databases/(default)/documents"
failed = 0


def token(uid: str, provider: str = "google.com") -> str:
    """Only the emulator takes a token without a signature."""

    def part(value: dict) -> str:
        return base64.urlsafe_b64encode(json.dumps(value).encode()).decode().rstrip("=")

    now = int(time.time())
    body = {
        "iss": "https://securetoken.google.com/demo-plantcare",
        "aud": "demo-plantcare",
        "sub": uid,
        "user_id": uid,
        "iat": now,
        "exp": now + 3600,
        "firebase": {"sign_in_provider": provider, "identities": {}},
    }
    return f"{part({'alg': 'none', 'typ': 'JWT'})}.{part(body)}."


def ask(path: str, body: dict | None, who: str | None) -> int:
    request = urllib.request.Request(
        f"http://{HOST}/v1/{path}",
        data=None if body is None else json.dumps(body).encode(),
        headers={"Content-Type": "application/json"}
        | ({"Authorization": f"Bearer {who}"} if who else {}),
    )
    try:
        with urllib.request.urlopen(request, timeout=30) as reply:
            return reply.status
    except urllib.error.HTTPError as error:
        return error.code


def value(it: object) -> dict:
    if isinstance(it, bool):
        return {"booleanValue": it}
    if isinstance(it, bytes):
        return {"bytesValue": base64.b64encode(it).decode()}
    if isinstance(it, int):
        return {"integerValue": str(it)}
    return {"stringValue": it}


def write(path: str, fields: dict, is_timed: bool = True) -> dict:
    made = {
        "update": {
            "name": f"{ROOT}/{path}",
            "fields": {name: value(it) for name, it in fields.items()},
        }
    }
    if is_timed:
        made["updateTransforms"] = [
            {"fieldPath": "savedAt", "setToServerValue": "REQUEST_TIME"}
        ]
    return made


def commit(*writes: dict, who: str | None) -> int:
    return ask(f"{ROOT}:commit", {"writes": list(writes)}, who)


def check(name: str, status: int, is_allowed: bool) -> None:
    global failed
    is_right = status == 200 if is_allowed else status == 403
    failed += not is_right
    print("ok  " if is_right else "FAIL", name, "" if is_right else f"({status})")


def account(uid: str, **more: object) -> dict:
    return write(f"gardens/{uid}", {"name": "Ann", "email": "ann@example.org"} | more)


def record(uid: str, kind: str = "plants", name: str = "p1", **more: object) -> dict:
    return write(f"gardens/{uid}/{kind}/{name}", {"name": "Tulasi", "updatedAt": 100} | more)


def main() -> None:
    ann, bob = token("ann"), token("bob")
    check("nobody signed in", commit(record("ann"), who=None), False)
    check("a guest", commit(record("ann"), who=token("ann", "anonymous")), False)
    check("somebody else's garden", commit(record("ann"), who=bob), False)
    check("with Google", commit(account("ann"), who=ann), True)
    check("with email", commit(account("ann"), who=token("ann", "password")), True)
    check("something else in the account", commit(account("ann", more="x"), who=ann), False)
    for kind in ("spaces", "plants", "rules", "care", "photos", "settings"):
        check(f"own {kind}", commit(record("ann", kind), who=ann), True)
    check("an unknown kind", commit(record("ann", "files"), who=ann), False)
    check("something newer", commit(record("ann", updatedAt=200), who=ann), True)
    check("something older", commit(record("ann", updatedAt=150), who=ann), False)
    check("without its time", commit(record("ann", name="p2", updatedAt="x"), who=ann), False)
    check("with a made-up time", commit(write("gardens/ann/plants/p3", {"updatedAt": 1}, False), who=ann), False)
    check("a full picture", commit(record("ann", "photos", "f1", picture=b"x" * 409600), who=ann), True)
    check("a picture that is too large", commit(record("ann", "photos", "f2", picture=b"x" * 409601), who=ann), False)
    check("a picture in a plant", commit(record("ann", picture=b"x", updatedAt=300), who=ann), False)
    check("too many fields", commit(record("ann", name="p4", **{f"a{n}": 1 for n in range(23)}), who=ann), False)
    check("a very long id", commit(record("ann", name="p" * 81), who=ann), False)
    for path in ("gardens/ann", "gardens/ann/plants/p1", "gardens/ann/plants"):
        check(f"reading own {path}", ask(f"{ROOT}/{path}", None, ann), True)
        check(f"others reading {path}", ask(f"{ROOT}/{path}", None, bob), False)
        check(f"nobody reading {path}", ask(f"{ROOT}/{path}", None, None), False)
    check("listing all gardens", ask(f"{ROOT}/gardens", None, ann), False)
    check("any other place", commit(write("users/ann", {"a": 1}), who=ann), False)
    gone = [{"delete": f"{ROOT}/{path}"} for path in ("gardens/ann/plants/p1", "gardens/ann")]
    check("others deleting", commit(*gone, who=bob), False)
    check("deleting everything", commit(*gone, who=ann), True)
    check("creating the deletion marker", commit(
        write("gardens/ann", {"deleting": True}), who=ann), True)
    check("retrying deletion", commit(
        write("gardens/ann", {"deleting": True}), who=ann), True)
    check("writing while deletion is pending", commit(record("ann"), who=ann), False)
    check("reopening a deleted garden", commit(account("ann"), who=ann), False)
    check("deleting the marker", commit(gone[-1], who=ann), False)
    check("clearing a record during deletion", commit(
        {"delete": f"{ROOT}/gardens/ann/photos/f1"}, who=ann), True)
    print("failed:", failed)
    sys.exit(failed > 0)


main()
