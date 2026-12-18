# Direct-to-Object-Storage Presigned Uploads and Multipart Streaming (Tải tệp Trực tiếp lên Object Storage với Presigned URLs và Multipart)

> **Category / Danh mục:** Backend & API Architecture | **Repository:** `vbc-official/api-file-upload-multipart-s3` | **License:** MIT

- **EN:** Architects scalable file upload pipelines using direct-to-S3/R2/GCS presigned URLs, multipart uploads, MIME/magic-byte verification, and asynchronous malware scanning.
- **VI:** **Tải tệp Trực tiếp lên Object Storage với Presigned URLs và Multipart** - Kiến trúc luồng tải tệp mở rộng cao bằng presigned URLs trực tiếp tới S3/R2/GCS, multipart uploads, kiểm tra MIME/magic-byte và quét mã độc bất đồng bộ.

---

## 1. Overview & Core Capabilities / Tổng quan & Chức năng

This bilingual SEO skill equips AI agents and practitioners with a complete, repeatable execution workflow for **Direct-to-Object-Storage Presigned Uploads and Multipart Streaming** (**Tải tệp Trực tiếp lên Object Storage với Presigned URLs và Multipart**):
1. **Input Schema Enforcement / Kiểm tra đầu vào:** Validates 4 required input fields before execution begins.
2. **Structured 5-Step Workflow / Quy trình 5 bước chuẩn:** Guides execution from discovery and standards checks through final deliverable generation.
3. **Guardrails & Quality Gate / Kiểm soát chất lượng:** Enforces domain rules, highlights common failure modes, and provides a 4-item verification checklist.

## 2. When to Use & Sample Prompts / Khi nào sử dụng & Câu lệnh mẫu

- Handling user file uploads (images, PDFs, videos, CSVs) without buffering large binaries through API server memory.
- Supporting multi-gigabyte uploads with resumable S3 multipart parts.
- Securing file ingestion against MIME spoofing, path traversal, and oversized payloads.

**Sample Prompts (EN / VI):**
- *"Use `api-file-upload-multipart-s3` to execute Direct-to-Object-Storage Presigned Uploads and Multipart Streaming for my current project."*
- *"Áp dụng skill `api-file-upload-multipart-s3` (Tải tệp Trực tiếp lên Object Storage với Presigned URLs và Multipart) cho dự án hiện tại và xuất checklist nghiệm thu."*
- *"Generate the required input template and verification checklist for Direct-to-Object-Storage Presigned Uploads and Multipart Streaming."*

## 3. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn

- Keep binaries off the API tier: issue short-lived presigned PUT/POST URLs so clients upload directly to object storage.
- Two-phase upload lifecycle: track files as PENDING_UPLOAD -> UPLOADED -> VERIFIED/QUARANTINED in the database.
- Never trust client filenames or Content-Type headers: generate UUID storage keys and inspect magic bytes asynchronously.

## 4. Required Inputs / Dữ liệu đầu vào

| Input Field | Requirement & Format |
| :--- | :--- |
| **Object Store** | AWS S3, Cloudflare R2, MinIO, or GCS bucket configuration and CORS policy. |
| **File Constraints** | Allowed MIME types, max file size (single PUT vs multipart > 100MB), and presign TTL (for example, 5-15 min). |
| **Verification Pipeline** | S3 event notification / webhook triggering magic-byte check, ClamAV scan, or image re-encoding. |
| **Access Model** | Private bucket with signed GET URLs/CloudFront cookies vs public CDN assets. |

**Sample JSON Payload (`input.json`):**
```json
{
  "Object Store": "<AWS S3, Cloudflare R2, MinIO, or GCS bucket conf>",
  "File Constraints": "<Allowed MIME types, max file size (single PUT vs>",
  "Verification Pipeline": "<S3 event notification / webhook triggering magic>",
  "Access Model": "<Private bucket with signed GET URLs/CloudFront c>"
}
```

## 5. Step-by-Step Workflow / Quy trình thực hiện từng bước

### Step 1: Create Upload Intent Endpoint
  - Expose POST /uploads/presign accepting filename, declared_mime, and size_bytes; validate against allowlists and tenant quotas.
  - Insert a PENDING file record with a server-generated UUID object key (never use the raw user filename in the storage path).

### Step 2: Issue Constrained Presigned URL or Multipart Session
  - For files <= 100MB, generate a presigned PUT/POST URL binding exact Content-Length / content-length-range and Content-Type conditions.
  - For large files, orchestrate S3 CreateMultipartUpload, presigned UploadPart URLs, and CompleteMultipartUpload.

### Step 3: Handle Upload Completion & Object Verification
  - Trigger verification via S3 Event Notification (SQS/EventBridge) or an explicit POST /uploads/{id}/complete that calls HeadObject.
  - Read the first bytes of the uploaded object to verify true magic-byte file signature (for example, PDF %PDF-, PNG header) against the declared type.

### Step 4: Quarantine, Scan, and Strip Metadata
  - Upload untrusted files to a quarantine prefix/bucket; move to the clean bucket only after malware scanning and EXIF/metadata stripping pass.
  - Serve user-uploaded downloads with Content-Disposition: attachment and X-Content-Type-Options: nosniff on a separate sandbox domain.

### Step 5: Clean Up Abandoned Pending Uploads
  - Configure S3 Lifecycle Rules to abort incomplete multipart uploads after 24 hours.
  - Run a scheduled job to expire stale PENDING database records.

## 6. Rules, Formulas & Guardrails / Quy tắc & Định mức kiểm soát

- Presigned URL TTL should be minimal (5-15 minutes for PUT, 1-15 minutes for private GET).
- Always enforce content-length-range in presigned POST policies so clients cannot upload a 50GB file using a 5MB-approved intent.
- Never serve untrusted HTML/SVG uploads inline from the main application origin (XSS risk).

## 7. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu

### Common Pitfalls to Avoid
- [!] Proxying multi-megabyte file streams through Node.js/Python API workers, causing OOM crashes and event-loop stalls.
- [!] Using req.body.filename directly in S3 keys, enabling path traversal or key-overwrite attacks.
- [!] Serving user-uploaded SVG files with Content-Type: image/svg+xml inline on the app domain, enabling stored XSS.

### Verification Checklist
- [ ] Presign intent endpoint with strict size/MIME allowlists and UUID key generation.
- [ ] S3/R2 bucket CORS and incomplete-multipart lifecycle rules.
- [ ] Post-upload HeadObject + magic-byte verification worker.
- [ ] Safe download headers (nosniff, attachment) and abandoned-upload cleanup.

## 8. Installation & Repository Layout / Hướng dẫn Cài đặt & Cấu trúc Kho

### Quick Install / Cài đặt nhanh
```bash
git clone https://github.com/vbc-official/api-file-upload-multipart-s3.git
```

- **Antigravity Plugin:** Copy this repository into `%USERPROFILE%\.gemini\config\plugins\api-file-upload-multipart-s3` (Windows) or `~/.gemini/config/plugins/api-file-upload-multipart-s3` (macOS/Linux).
- **Standalone Skill (Antigravity / Claude Code / Codex / Cursor / Gemini CLI):** Copy `skills/api-file-upload-multipart-s3/` into `.agents/skills/api-file-upload-multipart-s3` or `.claude/skills/api-file-upload-multipart-s3`.

### Repository Layout / Cấu trúc tệp
```text
api-file-upload-multipart-s3/
├── SKILL.md                              # Bilingual EN/VI agent instruction specification
├── skills/api-file-upload-multipart-s3/SKILL.md         # Plugin-compatible skill path
├── plugin.json                           # Antigravity plugin manifest
├── README.md                             # Bilingual EN/VI user & SEO guide
└── assets/icon.svg
```

## License / Giấy phép

MIT License - Copyright (c) 2026 Vietnam Enterprise Community Development Co., Ltd. (VBC).
