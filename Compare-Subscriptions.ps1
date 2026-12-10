#requires -Version 7.0
param(
    [Parameter(Mandatory, Position=0)][string]$Before,
    [Parameter(Mandatory, Position=1)][string]$After,
    [switch]$CompareFolders
)
$ErrorActionPreference = 'Stop'
function Read-Subscriptions([string]$File) {
    $document = [System.Xml.XmlDocument]::new()
    $document.XmlResolver = $null
    $reader = [System.Xml.XmlReader]::Create((Get-Item -LiteralPath $File).FullName)
    try { $document.Load($reader) } finally { $reader.Dispose() }
    if (-not $document.SelectSingleNode('/opml/body')) { throw "Missing OPML body in $File" }
    $feeds = [Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    foreach ($node in $document.SelectNodes('/opml/body//outline[@xmlUrl]')) {
        $url = $node.GetAttribute('xmlUrl').Trim()
        if (-not $url) { throw "Empty xmlUrl in $File" }
        if (!$feeds.ContainsKey($url)) { $feeds[$url] = [Collections.Generic.List[string]]::new() }
        $folders = @(foreach ($parent in $node.SelectNodes('ancestor::outline')) {
            if ($parent.HasAttribute('text')) { $parent.GetAttribute('text') } else { $parent.GetAttribute('title') }
        })
        $feeds[$url].Add((ConvertTo-Json -Compress -InputObject $folders))
    }
    return ,$feeds
}
try {
    $old = Read-Subscriptions $Before
    $new = Read-Subscriptions $After
    $missing = @($old.Keys | Where-Object { !$new.ContainsKey($_) } | Sort-Object -CaseSensitive)
    $added = @($new.Keys | Where-Object { !$old.ContainsKey($_) } | Sort-Object -CaseSensitive)
    $duplicates = @(foreach ($url in ($new.Keys | Sort-Object -CaseSensitive)) {
        if ($new[$url].Count -gt 1) { [ordered]@{ url=$url; count=$new[$url].Count } }
    })
    $report = [ordered]@{ before=$old.Count; after=$new.Count; missing=$missing; added=$added; duplicates=$duplicates }
    if ($CompareFolders) {
        $report.folderChanges = @(foreach ($url in ($new.Keys | Sort-Object -CaseSensitive)) {
            if (!$old.ContainsKey($url)) { continue }
            $from = [Collections.Generic.SortedSet[string]]::new($old[$url], [StringComparer]::Ordinal)
            $to = [Collections.Generic.SortedSet[string]]::new($new[$url], [StringComparer]::Ordinal)
            if (!$from.SetEquals($to)) {
                [ordered]@{url=$url; before=@(foreach ($p in $from) { ,(ConvertFrom-Json -NoEnumerate $p) })
                    after=@(foreach ($p in $to) { ,(ConvertFrom-Json -NoEnumerate $p) })}
            }
        })
    }
    $report | ConvertTo-Json -Depth 8
    if ($missing.Count -or $added.Count -or $duplicates.Count -or $report.folderChanges.Count) { exit 1 }
} catch { [Console]::Error.WriteLine($_.Exception.Message); exit 2 }
