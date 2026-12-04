"""Veröffentlichungsformat: Signatur, Manipulation, Rollback-Schutz, Inhaltsadressierung."""

import datetime as dt
import gzip
import hashlib
import json

import pytest
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

from studienfinder.publish import build_release, public_key_raw, shard_of, verify

NOW = dt.datetime(2026, 12, 5, 12, 0, tzinfo=dt.UTC)


@pytest.fixture(scope="module")
def release(tmp_path_factory):
    out = tmp_path_factory.mktemp("release")
    key = Ed25519PrivateKey.generate()
    res = build_release(out, key, now=NOW)
    return out, key, res


def test_signature_valid_and_tamper_detected(release):
    out, key, _ = release
    mbytes = (out / "manifest.json").read_bytes()
    sig = (out / "manifest.sig").read_text().strip()
    assert verify(mbytes, sig, public_key_raw(key))
    tampered = mbytes.replace(b'"mode": "normal"', b'"mode": "disabled"')
    assert tampered != mbytes and not verify(tampered, sig, public_key_raw(key))
    assert not verify(mbytes, sig, public_key_raw(Ed25519PrivateKey.generate()))


def test_packs_are_content_addressed_and_complete(release):
    out, _, res = release
    m = json.loads((out / "manifest.json").read_text())
    total = 0
    for p in m["packs"]:
        blob = (out / p["path"]).read_bytes()
        assert hashlib.sha256(blob).hexdigest() == p["sha256"] and len(blob) == p["bytes"]
        pack = json.loads(gzip.decompress(blob))
        assert pack["rule_schema_version"] == m["rule_schema_version"]
        for t in pack["trials"]:
            assert shard_of(t["nct_id"], 16) == pack["shard"]
            assert t["rules"]["cohorts"] is not None and t["eligibility"]["criteria_text"]
            for c in t["rules"]["criteria"]:
                for cond in c["conditions"]:
                    assert all(code["system"] in ("ICD-10-GM", "ORPHA", "OTHER") for code in cond.get("codes", []))
        total += len(pack["trials"])
    assert total == m["trial_count"] == 25
    assert m["expires_at"] > m["generated_at"] and m["sequence"] == 1
    assert (out / "NOTICE.txt").read_text().startswith("Studienfinder")


def test_sequence_increases_and_output_is_deterministic(release):
    out, key, _ = release
    first = json.loads((out / "manifest.json").read_text())
    second = build_release(out, key, now=NOW)["manifest"]
    assert second["sequence"] == first["sequence"] + 1
    assert [p["sha256"] for p in second["packs"]] == [p["sha256"] for p in first["packs"]]
    with pytest.raises(ValueError):
        build_release(out, key, now=NOW, sequence=1)  # Rollback auf eine alte Nummer
