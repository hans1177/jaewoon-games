#!/usr/bin/env python3
"""Optional, read-only boundary for ChatGPT first-party original handoff.

No image generation, credential/API access, scheduler, network, queue output,
Godot/Roblox write, approval or activation. The built-in ImageGen result's
image_url/output_hint does NOT provide an independently verifiable provider
receipt. Library's generated flag and a declared model string are not proof.
Exact byte matches are useful integrity evidence, not generation or approval.

Future authorized producer task: retain its actual returned original bytes,
exact SHA256/size, requested subject and view layout, tool provenance as
observed (not guessed model/version/seed), and a trusted task-to-project
handoff record. Verify that record through the actual supported authority,
then reuse the existing exact semantic/exposure approval (or already
authorized per-source review) and current missing-asset catalog. Existing
native job format: generated_original, reference_sha256, reference_proof
pointing to actual approval, approved_for_attempt. Run the established
vibe_native_batch.py with its dedup/history; no new scheduler or engine.
Never pass 2D-only artwork, already present sources, arbitrary claims or
local_stable_diffusion_cpp seed/model forged for first-party output. Native
fit/visual/placement approval remains separate.
Until a supported authenticated task receipt/authority is available, this
diagnostic returns HOLD even if every byte matches, and emits no queue.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import stat

MAX_RECEIPT = 1024 * 1024
MAX_SOURCE = 32 * 1024 * 1024
SHA = re.compile(r"[0-9a-f]{64}\Z")


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def is_sha(value):
    return isinstance(value, str) and SHA.fullmatch(value) is not None


def classify(receipt_raw, expected_receipt_sha, source_raw=None):
    # Digest pinning confirms identity only; the caller's pin is not authority.
    report = {"schema": "sea-ledger-chatgpt-source-boundary-v1",
              "status": "HOLD", "source_bytes_matched": False,
              "provider_authenticated": False, "approval_verified": False,
              "queue_emitted": False, "geometry_produced": False,
              "visual_approval": False, "production_activation": False}

    def hold(reason):
        return {**report, "reason": reason}

    if (not isinstance(receipt_raw, bytes) or not 0 < len(receipt_raw) <= MAX_RECEIPT
            or not is_sha(expected_receipt_sha) or digest(receipt_raw) != expected_receipt_sha):
        return hold("RECEIPT_MISSING_OR_HASH_MISMATCH")
    report["receipt_sha256"] = expected_receipt_sha
    try:
        receipt = json.loads(receipt_raw)
    except (ValueError, UnicodeDecodeError, RecursionError):
        return hold("RECEIPT_INVALID_JSON")
    if not isinstance(receipt, dict):
        return hold("RECEIPT_INVALID_JSON")
    # Historical real city sign and coach portrait export receipts establish
    # art provenance only, not the authority to create native 3D geometry.
    if isinstance(receipt.get("entries"), list) and isinstance(receipt.get("export"), str):
        return hold("LEGACY_ART_EXPORT_NOT_NATIVE_SOURCE_APPROVAL")
    if receipt.get("provider") == "local_stable_diffusion_cpp":
        return hold("USE_EXISTING_LOCAL_PROVIDER_HANDOFF")
    expected = receipt.get("source_sha256")
    size = receipt.get("source_bytes")
    if not is_sha(expected) or type(size) is not int or not 0 < size <= MAX_SOURCE:
        return hold("EXACT_SOURCE_IDENTITY_MISSING")
    if source_raw is None:
        return hold("SOURCE_BYTES_UNAVAILABLE")
    if (not isinstance(source_raw, bytes) or len(source_raw) != size
            or len(source_raw) > MAX_SOURCE or digest(source_raw) != expected):
        return hold("SOURCE_HASH_OR_SIZE_MISMATCH")
    report.update(source_sha256=expected, source_bytes=size, source_bytes_matched=True)
    # No recognized authenticated first-party task receipt exists here yet.
    # Even a declared provider/tool/model/approved_for_attempt or user-supplied
    # purported receipt URL must never unlock the production attempt.
    return hold("AUTHENTICATED_PRODUCER_AND_REVIEW_CONTRACT_UNAVAILABLE")


def bounded(path, limit):
    if path is None:
        return None
    try:
        info = path.lstat()
        if not stat.S_ISREG(info.st_mode) or not 0 < info.st_size <= limit:
            return None
        with path.open("rb") as stream:
            out = stream.read(limit + 1)
        return out if len(out) == info.st_size and len(out) <= limit else None
    except OSError:
        return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--receipt", type=Path, required=True)
    parser.add_argument("--receipt-sha256", required=True,
                        help="independently known artifact digest, not provider proof")
    parser.add_argument("--source", type=Path)
    args = parser.parse_args()
    result = classify(bounded(args.receipt, MAX_RECEIPT), args.receipt_sha256,
                      bounded(args.source, MAX_SOURCE))
    print(json.dumps(result, ensure_ascii=False, sort_keys=True))
    return 2  # HOLD: cannot be mistaken for a runnable native queue.


if __name__ == "__main__":
    raise SystemExit(main())
