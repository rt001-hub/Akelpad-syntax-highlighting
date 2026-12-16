$SourceDir = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$TargetDir = Join-Path $SourceDir "source_for_developers"
$Extensions = @(".coder")

Write-Host "Searching for files in: $SourceDir"

if (-not (Test-Path -LiteralPath $TargetDir)) {
    New-Item -ItemType Directory -Path $TargetDir | Out-Null
}

$updatedCount = 0
$utf8BomEncoding = [System.Text.UTF8Encoding]::new($true)
$preamble = $utf8BomEncoding.GetPreamble()

Get-ChildItem -LiteralPath $SourceDir -File | ForEach-Object {
    if ($_.Name.StartsWith(".")) { return }
    if ($Extensions -notcontains $_.Extension.ToLower()) { return }

    $rawBytes = [System.IO.File]::ReadAllBytes($_.FullName)
    if ($rawBytes.Length -eq 0) { return }

    # Strict check for UTF-16LE BOM (FF FE)
    if ($rawBytes.Length -lt 2 -or $rawBytes[0] -ne 0xFF -or $rawBytes[1] -ne 0xFE) {
        Write-Host "Skipped (no UTF-16LE BOM): $($_.Name)"
        return
    }

    $text = [System.Text.Encoding]::Unicode.GetString($rawBytes, 2, $rawBytes.Length - 2)

    # Build the target byte array directly without an intermediate [object[]]
    $byteCount = $utf8BomEncoding.GetByteCount($text)
    $newBytes = [byte[]]::new($preamble.Length + $byteCount)
    [System.Buffer]::BlockCopy($preamble, 0, $newBytes, 0, $preamble.Length)
    [void]$utf8BomEncoding.GetBytes($text, 0, $text.Length, $newBytes, $preamble.Length)

    $newFileName = "$($_.BaseName).utf8$($_.Extension)"
    $dstPath = Join-Path $TargetDir $newFileName

    if (Test-Path -LiteralPath $dstPath) {
        $existingBytes = [System.IO.File]::ReadAllBytes($dstPath)
        if ([System.Linq.Enumerable]::SequenceEqual($existingBytes, $newBytes)) {
            #Write-Host "Unchanged: $($_.Name)"
            return
        }
    }

    [System.IO.File]::WriteAllBytes($dstPath, $newBytes)
    Write-Host "Created / Updated: $($_.Name)"
    $updatedCount++
}

Write-Host "Done. Files updated: $updatedCount"
