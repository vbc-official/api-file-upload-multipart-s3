<#
.SYNOPSIS
PowerShell runner for standalone skill repository api-file-upload-multipart-s3.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal', 'Playbook')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/api-file-upload-multipart-s3'
)

$ErrorActionPreference = 'Stop'
$SkillId = '040'
$SkillSlug = 'api-file-upload-multipart-s3'
$RepoUrl = 'https://github.com/vbc-official/api-file-upload-multipart-s3.git'

$RequiredInputs = @(
    @{ Field = 'Object Store'; Detail = 'AWS S3, Cloudflare R2, MinIO, or GCS bucket configuration and CORS policy.' },
    @{ Field = 'File Constraints'; Detail = 'Allowed MIME types, max file size (single PUT vs multipart > 100MB), and presign TTL (for example, 5-15 min).' },
    @{ Field = 'Verification Pipeline'; Detail = 'S3 event notification / webhook triggering magic-byte check, ClamAV scan, or image re-encoding.' },
    @{ Field = 'Access Model'; Detail = 'Private bucket with signed GET URLs/CloudFront cookies vs public CDN assets.' }
)
$Checklist = @(
    'Presign intent endpoint with strict size/MIME allowlists and UUID key generation.',
    'S3/R2 bucket CORS and incomplete-multipart lifecycle rules.',
    'Post-upload HeadObject + magic-byte verification worker.',
    'Safe download headers (nosniff, attachment) and abandoned-upload cleanup.'
)

$WorkflowSteps = @(
    @{ Step = 'Create Upload Intent Endpoint'; Actions = @('Expose POST /uploads/presign accepting filename, declared_mime, and size_bytes; validate against allowlists and tenant quotas.', 'Insert a PENDING file record with a server-generated UUID object key (never use the raw user filename in the storage path).') },
    @{ Step = 'Issue Constrained Presigned URL or Multipart Session'; Actions = @('For files <= 100MB, generate a presigned PUT/POST URL binding exact Content-Length / content-length-range and Content-Type conditions.', 'For large files, orchestrate S3 CreateMultipartUpload, presigned UploadPart URLs, and CompleteMultipartUpload.') },
    @{ Step = 'Handle Upload Completion & Object Verification'; Actions = @('Trigger verification via S3 Event Notification (SQS/EventBridge) or an explicit POST /uploads/{id}/complete that calls HeadObject.', 'Read the first bytes of the uploaded object to verify true magic-byte file signature (for example, PDF %PDF-, PNG header) against the declared type.') },
    @{ Step = 'Quarantine, Scan, and Strip Metadata'; Actions = @('Upload untrusted files to a quarantine prefix/bucket; move to the clean bucket only after malware scanning and EXIF/metadata stripping pass.', 'Serve user-uploaded downloads with Content-Disposition: attachment and X-Content-Type-Options: nosniff on a separate sandbox domain.') },
    @{ Step = 'Clean Up Abandoned Pending Uploads'; Actions = @('Configure S3 Lifecycle Rules to abort incomplete multipart uploads after 24 hours.', 'Run a scheduled job to expire stale PENDING database records.') }
)
$Rules = @(
    'Presigned URL TTL should be minimal (5-15 minutes for PUT, 1-15 minutes for private GET).',
    'Always enforce content-length-range in presigned POST policies so clients cannot upload a 50GB file using a 5MB-approved intent.',
    'Never serve untrusted HTML/SVG uploads inline from the main application origin (XSS risk).'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Direct-to-Object-Storage Presigned Uploads and Multipart Streaming'
            Category = 'Backend & API Architecture'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Playbook' {
        Write-Output "Playbook for $SkillSlug ($SkillId)"
        for ($i = 0; $i -lt $WorkflowSteps.Count; $i++) {
            Write-Output ("{0}. {1}" -f ($i + 1), $WorkflowSteps[$i].Step)
            foreach ($act in $WorkflowSteps[$i].Actions) { Write-Output "   - $act" }
        }
        Write-Output "Rules:"
        foreach ($r in $Rules) { Write-Output "  * $r" }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
