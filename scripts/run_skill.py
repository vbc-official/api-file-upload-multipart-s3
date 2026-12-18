#!/usr/bin/env python3
"""Python runner and input validator for api-file-upload-multipart-s3."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
  "id": "040",
  "slug": "api-file-upload-multipart-s3",
  "title": "Direct-to-Object-Storage Presigned Uploads and Multipart Streaming",
  "description": "Architects scalable file upload pipelines using direct-to-S3/R2/GCS presigned URLs, multipart uploads, MIME/magic-byte verification, and asynchronous malware scanning.",
  "category": "Backend & API Architecture",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Object Store",
      "detail": "AWS S3, Cloudflare R2, MinIO, or GCS bucket configuration and CORS policy."
    },
    {
      "field": "File Constraints",
      "detail": "Allowed MIME types, max file size (single PUT vs multipart > 100MB), and presign TTL (for example, 5-15 min)."
    },
    {
      "field": "Verification Pipeline",
      "detail": "S3 event notification / webhook triggering magic-byte check, ClamAV scan, or image re-encoding."
    },
    {
      "field": "Access Model",
      "detail": "Private bucket with signed GET URLs/CloudFront cookies vs public CDN assets."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Create Upload Intent Endpoint",
      "actions": [
        "Expose POST /uploads/presign accepting filename, declared_mime, and size_bytes; validate against allowlists and tenant quotas.",
        "Insert a PENDING file record with a server-generated UUID object key (never use the raw user filename in the storage path)."
      ]
    },
    {
      "stepTitle": "Issue Constrained Presigned URL or Multipart Session",
      "actions": [
        "For files <= 100MB, generate a presigned PUT/POST URL binding exact Content-Length / content-length-range and Content-Type conditions.",
        "For large files, orchestrate S3 CreateMultipartUpload, presigned UploadPart URLs, and CompleteMultipartUpload."
      ]
    },
    {
      "stepTitle": "Handle Upload Completion & Object Verification",
      "actions": [
        "Trigger verification via S3 Event Notification (SQS/EventBridge) or an explicit POST /uploads/{id}/complete that calls HeadObject.",
        "Read the first bytes of the uploaded object to verify true magic-byte file signature (for example, PDF %PDF-, PNG header) against the declared type."
      ]
    },
    {
      "stepTitle": "Quarantine, Scan, and Strip Metadata",
      "actions": [
        "Upload untrusted files to a quarantine prefix/bucket; move to the clean bucket only after malware scanning and EXIF/metadata stripping pass.",
        "Serve user-uploaded downloads with Content-Disposition: attachment and X-Content-Type-Options: nosniff on a separate sandbox domain."
      ]
    },
    {
      "stepTitle": "Clean Up Abandoned Pending Uploads",
      "actions": [
        "Configure S3 Lifecycle Rules to abort incomplete multipart uploads after 24 hours.",
        "Run a scheduled job to expire stale PENDING database records."
      ]
    }
  ],
  "rules": [
    "Presigned URL TTL should be minimal (5-15 minutes for PUT, 1-15 minutes for private GET).",
    "Always enforce content-length-range in presigned POST policies so clients cannot upload a 50GB file using a 5MB-approved intent.",
    "Never serve untrusted HTML/SVG uploads inline from the main application origin (XSS risk)."
  ],
  "pitfalls": [
    "Proxying multi-megabyte file streams through Node.js/Python API workers, causing OOM crashes and event-loop stalls.",
    "Using req.body.filename directly in S3 keys, enabling path traversal or key-overwrite attacks.",
    "Serving user-uploaded SVG files with Content-Type: image/svg+xml inline on the app domain, enabling stored XSS."
  ],
  "checklist": [
    "Presign intent endpoint with strict size/MIME allowlists and UUID key generation.",
    "S3/R2 bucket CORS and incomplete-multipart lifecycle rules.",
    "Post-upload HeadObject + magic-byte verification worker.",
    "Safe download headers (nosniff, attachment) and abandoned-upload cleanup."
  ]
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
