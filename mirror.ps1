$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = 'c:\Users\31621\Desktop\RMKluswerk'
$baseTag = '<base href="https://kluskunst.nl/">'

function Get-LocUrlsFromXmlText([string]$xmlText) {
  [regex]::Matches($xmlText, '<loc><!\[CDATA\[(.*?)\]\]></loc>|<loc>(.*?)</loc>') | ForEach-Object {
    if ($_.Groups[1].Value) { $_.Groups[1].Value } else { $_.Groups[2].Value }
  }
}

$rootSitemap = (Invoke-WebRequest -Uri 'https://kluskunst.nl/wp-sitemap.xml' -UseBasicParsing).Content
$sitemapUrls = Get-LocUrlsFromXmlText $rootSitemap | Sort-Object -Unique
if (-not $sitemapUrls) { throw 'Geen sitemap-URLs gevonden.' }

$pageUrls = @()
foreach ($sm in $sitemapUrls) {
  try {
    $xmlText = (Invoke-WebRequest -Uri $sm -UseBasicParsing).Content
    $pageUrls += Get-LocUrlsFromXmlText $xmlText
  } catch {
    Write-Warning "Kon sitemap niet lezen: $sm"
  }
}

$pageUrls = $pageUrls |
  Where-Object { $_ -like 'https://kluskunst.nl/*' } |
  Where-Object { $_ -notmatch '/wp-json/' } |
  Sort-Object -Unique

$written = New-Object System.Collections.Generic.List[string]
$failed = New-Object System.Collections.Generic.List[string]

foreach ($u in $pageUrls) {
  try {
    $uri = [System.Uri]$u
    $path = $uri.AbsolutePath
    if ([string]::IsNullOrWhiteSpace($path) -or $path -eq '/') {
      $rel = 'index.html'
    } else {
      $rel = ($path.Trim('/') + '/index.html')
    }

    $target = Join-Path $root $rel
    $dir = Split-Path $target -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

    $html = (Invoke-WebRequest -Uri $u -UseBasicParsing).Content
    if ($html -match '<head[^>]*>') {
      $html = [regex]::Replace($html, '<head[^>]*>', { param($m) "$($m.Value)$baseTag" }, 1)
    }

    [System.IO.File]::WriteAllText($target, $html, [System.Text.Encoding]::UTF8)
    $written.Add($rel) | Out-Null
  } catch {
    $failed.Add($u) | Out-Null
  }
}

$written | Set-Content -Path (Join-Path $root '_mirrored_files.txt') -Encoding UTF8
$failed | Set-Content -Path (Join-Path $root '_mirror_failed_urls.txt') -Encoding UTF8
Write-Output "Mirrored: $($written.Count) | Failed: $($failed.Count)"
