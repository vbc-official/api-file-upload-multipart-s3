---
name: api-file-upload-multipart-s3
description: >-
  Use when: Handling user file uploads (images, PDFs, videos, CSVs) without buffering large binaries through API server memory. Architects scalable file upload pipelines using direct-to-S3/R2/GCS presigned URLs, multipart uploads, MIME/magic-byte verification, and asynchronous malware scanning. Produces: Presign intent endpoint with strict size/MIME allowlists and UUID key generation. | Kích hoạt khi cần: Tải tệp Trực tiếp lên Object Storage với Presigned URLs và Multipart - Kiến trúc luồng tải tệp mở rộng cao bằng presigned URLs trực tiếp tới S3/R2/GCS, multipart uploads, kiểm tra MIME/magic-byte và quét mã độc bất đồng bộ..
---

# Direct-to-Object-Storage Presigned Uploads and Multipart Streaming (Tải tệp Trực tiếp lên Object Storage với Presigned URLs và Multipart)

> **Language Rule / Quy tắc ngôn ngữ:** Respond in the user's language (English or Vietnamese) or bilingually when requested.
> **Category / Danh mục:** Backend & API Architecture | **Repository:** `vbc-official/api-file-upload-multipart-s3`
> **VI Summary:** Kiến trúc luồng tải tệp mở rộng cao bằng presigned URLs trực tiếp tới S3/R2/GCS, multipart uploads, kiểm tra MIME/magic-byte và quét mã độc bất đồng bộ.

## 1. When to Use / Khi nào kích hoạt
- Handling user file uploads (images, PDFs, videos, CSVs) without buffering large binaries through API server memory.
- Supporting multi-gigabyte uploads with resumable S3 multipart parts.
- Securing file ingestion against MIME spoofing, path traversal, and oversized payloads.

## 2. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn
- Keep binaries off the API tier: issue short-lived presigned PUT/POST URLs so clients upload directly to object storage.
- Two-phase upload lifecycle: track files as PENDING_UPLOAD -> UPLOADED -> VERIFIED/QUARANTINED in the database.
- Never trust client filenames or Content-Type headers: generate UUID storage keys and inspect magic bytes asynchronously.

## 3. Required Inputs / Dữ liệu đầu vào
| Input Field | Requirement & Format |
| :--- | :--- |
| **Object Store** | AWS S3, Cloudflare R2, MinIO, or GCS bucket configuration and CORS policy. |
| **File Constraints** | Allowed MIME types, max file size (single PUT vs multipart > 100MB), and presign TTL (for example, 5-15 min). |
| **Verification Pipeline** | S3 event notification / webhook triggering magic-byte check, ClamAV scan, or image re-encoding. |
| **Access Model** | Private bucket with signed GET URLs/CloudFront cookies vs public CDN assets. |

## 4. Step-by-Step Workflow / Quy trình thực hiện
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

## 5. Rules, Formulas & Guardrails / Quy tắc kiểm soát
- Presigned URL TTL should be minimal (5-15 minutes for PUT, 1-15 minutes for private GET).
- Always enforce content-length-range in presigned POST policies so clients cannot upload a 50GB file using a 5MB-approved intent.
- Never serve untrusted HTML/SVG uploads inline from the main application origin (XSS risk).

## 6. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu
### Common Pitfalls to Avoid
- [!] Proxying multi-megabyte file streams through Node.js/Python API workers, causing OOM crashes and event-loop stalls.
- [!] Using req.body.filename directly in S3 keys, enabling path traversal or key-overwrite attacks.
- [!] Serving user-uploaded SVG files with Content-Type: image/svg+xml inline on the app domain, enabling stored XSS.

### Verification Checklist
- [ ] Presign intent endpoint with strict size/MIME allowlists and UUID key generation.
- [ ] S3/R2 bucket CORS and incomplete-multipart lifecycle rules.
- [ ] Post-upload HeadObject + magic-byte verification worker.
- [ ] Safe download headers (nosniff, attachment) and abandoned-upload cleanup.
