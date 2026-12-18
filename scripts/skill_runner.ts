import fs from "node:fs";
import path from "node:path";

export interface SkillInputSpec {
  field: string;
  detail: string;
}

export interface WorkflowStepSpec {
  stepTitle: string;
  actions: string[];
}

export interface SkillSpecification {
  id: string;
  slug: string;
  title: string;
  description: string;
  category: string;
  language: string;
  inputsRequired: SkillInputSpec[];
  workflowSteps: WorkflowStepSpec[];
  rules: string[];
  pitfalls: string[];
  checklist: string[];
}

export interface ValidationSummary {
  slug: string;
  ready: boolean;
  readinessPercent: number;
  presentFields: string[];
  missingFields: string[];
}

export const SKILL_SPEC: SkillSpecification = {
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
};

export function createInputTemplate(): Record<string, string> {
  const template: Record<string, string> = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    template[item.field] = "";
  }
  return template;
}

export function validateSkillInput(payload: Record<string, unknown>): ValidationSummary {
  const presentFields: string[] = [];
  const missingFields: string[] = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const raw = payload[item.field];
    const hasValue = raw !== undefined && raw !== null && String(raw).trim().length > 0;
    if (hasValue) presentFields.push(item.field);
    else missingFields.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const readinessPercent = total > 0 ? Math.round((presentFields.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missingFields.length === 0, readinessPercent, presentFields, missingFields };
}

function runCli(): void {
  const args = process.argv.slice(2);
  if (args.includes("--checklist")) {
    console.log(SKILL_SPEC.checklist.map((item, idx) => `${idx + 1}. [ ] ${item}`).join("\n"));
    return;
  }
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const outPath = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(outPath, JSON.stringify(createInputTemplate(), null, 2) + "\n", "utf8");
    console.log("Wrote template:", outPath);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const parsed = JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")) as Record<string, unknown>;
    const result = validateSkillInput(parsed);
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    inputs: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (process.argv[1] && process.argv[1].endsWith("skill_runner.ts")) {
  runCli();
}
