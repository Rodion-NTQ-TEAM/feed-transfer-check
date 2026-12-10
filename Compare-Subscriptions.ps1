#requires -Version 7.0
param(
    [Parameter(Mandatory, Position=0)][string]$Before,
    [Parameter(Mandatory, Position=1)][string]$After
)
$ErrorActionPreference = 'Stop'
function Read-Subscriptions([string]$File) {
    $document = [System.Xml.XmlDocument]::new()
    $document.XmlResolver = $null
    $reader = [System.Xml.XmlReader]::Create((Get-Item -LiteralPath $File).FullName)
    try { $document.Load($reader) } finally { $reader.Dispose() }
    if (-not $document.SelectSingleNode('/opml/body')) { throw "Missing OPML body in $File" }
    $feeds = [Collections.Generic.Dictionary[string,int]]::new([StringComparer]::Ordinal)
    foreach ($node in $document.SelectNodes('/opml/body//outline[@xmlUrl]')) {
        $url = $node.GetAttribute('xmlUrl').Trim()
        if (-not $url) { throw "Empty xmlUrl in $File" }
        if (!$feeds.ContainsKey($url)) { $feeds[$url] = 0 }
        $feeds[$url]++
    }
    return ,$feeds
}
try {
    $old = Read-Subscriptions $Before
    $new = Read-Subscriptions $After
    $missing = @($old.Keys | Where-Object { !$new.ContainsKey($_) } | Sort-Object -CaseSensitive)
    $added = @($new.Keys | Where-Object { !$old.ContainsKey($_) } | Sort-Object -CaseSensitive)
    $duplicates = @(foreach ($url in ($new.Keys | Sort-Object -CaseSensitive)) {
        if ($new[$url] -gt 1) { [ordered]@{ url=$url; count=$new[$url] } }
    })
    [ordered]@{ before=$old.Count; after=$new.Count; missing=$missing; added=$added; duplicates=$duplicates } | ConvertTo-Json -Depth 4
    if ($missing.Count -or $added.Count -or $duplicates.Count) { exit 1 }
} catch { [Console]::Error.WriteLine($_.Exception.Message); exit 2 }
