<#
 Repair-FlashSave.ps1
 Repairs bloated .flash saves from Beetle NeoPop (The King of Fighters: Battle de Paradise).

 Usage: drag the .flash file onto "Repair-FlashSave.bat"
        (or run: .\Repair-FlashSave.ps1 "path\to\save.flash")

 Options:
   -Page N           Keep page N (1 = oldest). Default: the last page (most recent save).
   -SeparateOutput   Write "<name>_repaired.flash" instead of overwriting the original.
#>
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Path,
    [int]$Page = 0,
    [switch]$SeparateOutput
)

$ErrorActionPreference = 'Stop'
$HEADER_SIZE  = 16      # 8 bytes file header + 8 bytes block header
$PAGE_SIZE    = 256     # every in-game save appends 256 bytes
$FLASH_ADDR   = 0x3F8000

try {
    $Path = (Resolve-Path -LiteralPath $Path).Path
    $bytes = [System.IO.File]::ReadAllBytes($Path)

    if ($bytes.Length -lt ($HEADER_SIZE + $PAGE_SIZE)) { throw "File too small to be a valid save ($($bytes.Length) bytes)." }

    $id          = [BitConverter]::ToUInt16($bytes, 0)
    $blockCount  = [BitConverter]::ToUInt16($bytes, 2)
    $totalSize   = [BitConverter]::ToUInt32($bytes, 4)
    $address     = [BitConverter]::ToUInt32($bytes, 8)
    $dataSize    = [BitConverter]::ToUInt32($bytes, 12)

    if ($id -ne 0x53)             { throw "Invalid signature (expected 0x0053, found 0x$($id.ToString('X4')))." }
    if ($blockCount -ne 1)        { throw "Unexpected format: $blockCount blocks (expected 1)." }
    if ($address -ne $FLASH_ADDR) { throw "Unexpected start address: 0x$($address.ToString('X'))." }

    # Use what is actually in the file (protects against truncated files)
    $actualData = $bytes.Length - $HEADER_SIZE
    if ($dataSize -ne $actualData -or $totalSize -ne $bytes.Length) {
        Write-Host "Warning: header says $totalSize/$dataSize bytes, file has $($bytes.Length). Using the real size." -ForegroundColor Yellow
    }
    $pageCount = [int][Math]::Floor($actualData / $PAGE_SIZE)
    if ($pageCount -lt 1) { throw "No complete page found." }

    if ($pageCount -eq 1 -and $Page -le 1 -and $dataSize -eq $PAGE_SIZE -and $totalSize -eq $bytes.Length) {
        Write-Host "The save is already at its original size (1 page). Nothing to do." -ForegroundColor Green
        return
    }

    if ($Page -eq 0) { $Page = $pageCount }
    if ($Page -lt 1 -or $Page -gt $pageCount) { throw "-Page must be between 1 and $pageCount." }

    # AP of each page (24-bit little-endian at page offset 0x5E) - informational only
    $apValues = @(for ($i = 0; $i -lt $pageCount; $i++) {
        $o = $HEADER_SIZE + $i * $PAGE_SIZE + 0x5E
        [int]($bytes[$o] + ($bytes[$o + 1] -shl 8) + ($bytes[$o + 2] -shl 16))
    })
    if ($pageCount -ge 32) {
        Write-Host "Save is full: $pageCount pages (8 KB limit). This is what locks the game." -ForegroundColor Yellow
    }
    $maxAp = ($apValues | Measure-Object -Maximum).Maximum
    $chosenAp = $apValues[$Page - 1]
    if ($chosenAp -lt $maxAp) {
        $maxPage = [Array]::IndexOf($apValues, [int]$maxAp) + 1
        Write-Host "Note: page $maxPage has a higher AP ($maxAp) than the kept page ($chosenAp)." -ForegroundColor Yellow
        Write-Host "      If the game does not load the expected progress, restore the backup and use -Page $maxPage." -ForegroundColor Yellow
    }

    # 1) BACKUP of the original
    $folder    = [System.IO.Path]::GetDirectoryName($Path)
    $name      = [System.IO.Path]::GetFileNameWithoutExtension($Path)
    $ext       = [System.IO.Path]::GetExtension($Path)
    $timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $backup    = Join-Path $folder "$name.backup_$timestamp$ext"
    [System.IO.File]::Copy($Path, $backup, $false)
    Write-Host "Backup created: $backup"

    # 2) Build the new save: recalculated header + 1 page
    $repaired = New-Object byte[] ($HEADER_SIZE + $PAGE_SIZE)
    [Array]::Copy($bytes, 0, $repaired, 0, 8)                                  # id + block count
    [BitConverter]::GetBytes([uint32]$repaired.Length).CopyTo($repaired, 4)    # total size
    [BitConverter]::GetBytes([uint32]$FLASH_ADDR).CopyTo($repaired, 8)         # start address
    [BitConverter]::GetBytes([uint32]$PAGE_SIZE).CopyTo($repaired, 12)         # data size
    $source = $HEADER_SIZE + ($Page - 1) * $PAGE_SIZE
    [Array]::Copy($bytes, $source, $repaired, $HEADER_SIZE, $PAGE_SIZE)

    # 3) Write
    $target = if ($SeparateOutput) { Join-Path $folder "${name}_repaired$ext" } else { $Path }
    [System.IO.File]::WriteAllBytes($target, $repaired)

    $ap = $repaired[$HEADER_SIZE + 0x5E] + ($repaired[$HEADER_SIZE + 0x5F] -shl 8) + ($repaired[$HEADER_SIZE + 0x60] -shl 16)
    Write-Host "Repaired: $($bytes.Length) -> $($repaired.Length) bytes (kept page $Page of $pageCount; AP read: $ap)." -ForegroundColor Green
    Write-Host "Output file: $target"
}
catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "No file was changed (if a backup exists, the original is intact)."
}
finally {
    Write-Host ""
    Read-Host "Press ENTER to close"
}
