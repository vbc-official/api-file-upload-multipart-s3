#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="040"
SKILL_SLUG="api-file-upload-multipart-s3"
REPO_URL="https://github.com/vbc-official/api-file-upload-multipart-s3.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Object Store" "AWS S3, Cloudflare R2, MinIO, or GCS bucket configuration and CORS policy."
  printf '  - %s: %s\n' "File Constraints" "Allowed MIME types, max file size (single PUT vs multipart > 100MB), and presign TTL (for example, 5-15 min)."
  printf '  - %s: %s\n' "Verification Pipeline" "S3 event notification / webhook triggering magic-byte check, ClamAV scan, or image re-encoding."
  printf '  - %s: %s\n' "Access Model" "Private bucket with signed GET URLs/CloudFront cookies vs public CDN assets."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Presign intent endpoint with strict size/MIME allowlists and UUID key generation."
  printf '%s\n' "2. [ ] S3/R2 bucket CORS and incomplete-multipart lifecycle rules."
  printf '%s\n' "3. [ ] Post-upload HeadObject + magic-byte verification worker."
  printf '%s\n' "4. [ ] Safe download headers (nosniff, attachment) and abandoned-upload cleanup."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
