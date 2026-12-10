#requires -Version 7.0
$ErrorActionPreference = 'Stop'
$directory = [IO.Directory]::CreateTempSubdirectory()
try {
    $left = Join-Path $directory.FullName 'before.opml'
    $right = Join-Path $directory.FullName 'after.opml'
    $script = Join-Path $PSScriptRoot 'Compare-Subscriptions.ps1'
    $before = '<opml><body><outline text="Music"><outline xmlUrl="https://example.org/A"/><outline xmlUrl="https://example.org/a"/></outline></body></opml>'
    Set-Content -LiteralPath $left -Value $before
    Set-Content -LiteralPath $right -Value $before
    $result = pwsh -NoProfile -File $script $left $right | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0 -or $result.before -ne 2) { throw 'Equal lists failed' }
    Set-Content -LiteralPath $right -Value ($before.Replace('Music','MUSIC'))
    $result = pwsh -NoProfile -File $script $left $right -CompareFolders | ConvertFrom-Json
    if ($LASTEXITCODE -ne 1 -or $result.folderChanges.Count -ne 2 -or $result.folderChanges[0].after[0][0] -cne 'MUSIC') { throw 'Folder change missed' }
    Set-Content -LiteralPath $right -Value ($before.Replace('/A"', '/a"'))
    $result = pwsh -NoProfile -File $script $left $right | ConvertFrom-Json
    if ($LASTEXITCODE -ne 1 -or $result.missing[0] -cne 'https://example.org/A' -or $result.duplicates[0].count -ne 2) { throw 'Missing feed or duplicate not detected' }
    Set-Content -LiteralPath $right -Value '<invalid/>'
    $null = pwsh -NoProfile -File $script $left $right 2>$null
    if ($LASTEXITCODE -ne 2) { throw 'Invalid OPML accepted' }
    'Passed equal, missing, duplicate and invalid OPML checks.'
} finally {
    [IO.File]::Delete($left)
    [IO.File]::Delete($right)
    $directory.Delete()
}
