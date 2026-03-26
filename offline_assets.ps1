$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'
$root   = 'c:\Users\31621\Desktop\RMKluswerk'
$domain = 'https://kluskunst.nl'

# ── helpers ──────────────────────────────────────────────────────────────────
function Get-LocalRelPath([string]$url) {
    $url = $url -replace '[?#].*$', ''          # strip query string and fragment
    $url = $url -replace '^https?://kluskunst\.nl', ''
    return $url.TrimStart('/')
}

function Save-RemoteFile([string]$url) {
    $rel  = Get-LocalRelPath $url
    if (-not $rel -or $rel -match '^https?://' -or $rel.Length -lt 3) { return $false }
    $dest = Join-Path $root $rel
    $dir  = Split-Path $dest -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory $dir -Force | Out-Null }
    if (Test-Path $dest) { return $true }   # already on disk
    try {
        Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing -TimeoutSec 30
        return $true
    } catch { return $false }
}

function Is-Asset([string]$url) {
    $url -match '/[^/]+\.(css|js|woff2?|ttf|eot|svg|png|jpe?g|webp|gif|ico)'
}

# ── PHASE 1 – collect asset URLs from all HTML pages ─────────────────────────
Write-Host "`n[Phase 1] Scanning HTML for asset URLs…"
$assetSet = [System.Collections.Generic.HashSet[string]]::new(
    [System.StringComparer]::OrdinalIgnoreCase)

foreach ($f in (Get-ChildItem $root -Filter index.html -Recurse -File)) {
    $html = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)

    # src="…" / href="…" absolute kluskunst.nl
    [regex]::Matches($html, '(?:src|href)="(https://kluskunst\.nl/[^"]+)"') |
        ForEach-Object {
            $u = $_.Groups[1].Value
            if (Is-Asset $u) { $assetSet.Add($u) | Out-Null }
        }

    # srcset="url1 Nw, url2 Mw, …"
    [regex]::Matches($html, 'srcset="([^"]+)"') | ForEach-Object {
        $_.Groups[1].Value -split ',\s*' | ForEach-Object {
            $u = ($_ -split '\s+')[0].Trim()
            if ($u -match '^https://kluskunst\.nl/' -and (Is-Asset $u)) {
                $assetSet.Add($u) | Out-Null
            }
        }
    }

    # url(…) in inline style blocks
    [regex]::Matches($html, 'url\([''"]?(https://kluskunst\.nl/[^''"\)\s]+)[''"]?\)') |
        ForEach-Object {
            $u = $_.Groups[1].Value
            if (Is-Asset $u) { $assetSet.Add($u) | Out-Null }
        }
}
Write-Host "[Phase 1] $($assetSet.Count) unique asset URLs found"

# ── PHASE 2 – download all assets ────────────────────────────────────────────
Write-Host "`n[Phase 2] Downloading assets…"
$ok = 0; $failList = [System.Collections.Generic.List[string]]::new()
foreach ($u in $assetSet) {
    if (Save-RemoteFile $u) { $ok++ } else { $failList.Add($u) | Out-Null }
}
Write-Host "[Phase 2] Downloaded: $ok  |  Failed: $($failList.Count)"
if ($failList.Count -gt 0) {
    $failList | Set-Content (Join-Path $root '_failed_assets.txt') -Encoding UTF8
    Write-Host "          -> Failed list: _failed_assets.txt"
}

# ── PHASE 3 – scan downloaded CSS files for additional url() references ───────
Write-Host "`n[Phase 3] Scanning downloaded CSS for url() font/image references…"
$cssSet = [System.Collections.Generic.HashSet[string]]::new(
    [System.StringComparer]::OrdinalIgnoreCase)

foreach ($cf in (Get-ChildItem $root -Filter '*.css' -Recurse -File)) {
    $css = [System.IO.File]::ReadAllText($cf.FullName, [System.Text.Encoding]::UTF8)
    [regex]::Matches($css, 'url\([''"]?(https://kluskunst\.nl/[^''"\)\s]+)[''"]?\)') |
        ForEach-Object {
            $u = $_.Groups[1].Value
            if (Is-Asset $u) { $cssSet.Add($u) | Out-Null }
        }
}
$cssOk = 0
foreach ($u in $cssSet) { if (Save-RemoteFile $u) { $cssOk++ } }
Write-Host "[Phase 3] CSS-referenced assets downloaded: $cssOk"

# ── PHASE 4 – rewrite HTML: https://kluskunst.nl/ → /  +  update base tag ────
Write-Host "`n[Phase 4] Rewriting HTML asset references to root-relative paths…"
$htmlPatched = 0
foreach ($f in (Get-ChildItem $root -Filter index.html -Recurse -File)) {
    $html = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
    $orig = $html

    # All absolute kluskunst.nl URLs → root-relative
    $html = $html -replace 'https://kluskunst\.nl/', '/'

    # Change base tag to / so root-relative nav links keep working on local server
    $html = $html -replace '<base\s+href="[^"]*"[^>]*/?>',
                            '<base href="/">'

    if ($html -ne $orig) {
        [System.IO.File]::WriteAllText($f.FullName, $html, [System.Text.Encoding]::UTF8)
        $htmlPatched++
    }
}
Write-Host "[Phase 4] HTML files rewritten: $htmlPatched"

# ── PHASE 5 – rewrite downloaded CSS url() references ────────────────────────
Write-Host "`n[Phase 5] Rewriting CSS url() references to root-relative paths…"
$cssPatched = 0
foreach ($cf in (Get-ChildItem $root -Filter '*.css' -Recurse -File)) {
    $css = [System.IO.File]::ReadAllText($cf.FullName, [System.Text.Encoding]::UTF8)
    $orig = $css
    $css = $css -replace 'https://kluskunst\.nl/', '/'
    if ($css -ne $orig) {
        [System.IO.File]::WriteAllText($cf.FullName, $css, [System.Text.Encoding]::UTF8)
        $cssPatched++
    }
}
Write-Host "[Phase 5] CSS files rewritten: $cssPatched"

# ── PHASE 6 – rewrite downloaded JS bundles ───────────────────────────────────
Write-Host "`n[Phase 6] Rewriting JS bundles for absolute kluskunst.nl references…"
$jsPatched = 0
foreach ($jf in (Get-ChildItem $root -Filter '*.js' -Recurse -File)) {
    $js = [System.IO.File]::ReadAllText($jf.FullName, [System.Text.Encoding]::UTF8)
    $orig = $js
    $js = $js -replace 'https://kluskunst\.nl/', '/'
    if ($js -ne $orig) {
        [System.IO.File]::WriteAllText($jf.FullName, $js, [System.Text.Encoding]::UTF8)
        $jsPatched++
    }
}
Write-Host "[Phase 6] JS files rewritten: $jsPatched"

# ── SUMMARY ───────────────────────────────────────────────────────────────────
$totalHtml = (Get-ChildItem $root -Filter index.html -Recurse -File).Count
$totalCss  = (Get-ChildItem $root -Filter '*.css' -Recurse -File).Count
$totalJs   = (Get-ChildItem $root -Filter '*.js' -Recurse -File).Count
$totalImg  = (Get-ChildItem $root -Recurse -File -Include *.jpg,*.jpeg,*.png,*.webp,*.gif,*.svg,*.ico).Count
$totalFont = (Get-ChildItem $root -Recurse -File -Include *.woff,*.woff2,*.ttf,*.eot).Count

Write-Host @"

════════════════════════════ GEREED ════════════════════════════
HTML-pagina's  : $totalHtml
CSS-bestanden  : $totalCss
JS-bestanden   : $totalJs
Afbeeldingen   : $totalImg
Fonts          : $totalFont
════════════════════════════════════════════════════════════════
Site werkt nu lokaal via een HTTP-server (bijv. VS Code Live Server).
Open index.html met Live Server → Ctrl+Shift+P → 'Open with Live Server'

BEPERKING: Google Fonts (fonts.gstatic.com) laden nog extern.
Voeg internet toe of installeer de Poppins-font lokaal om dat op te lossen.
"@
