# Rabbit-fresh homepage asset downloader (resumable)
# Reads data/*.json, downloads remote images into assets/, writes manifest.csv
# Skips files already on disk with non-zero size, so it can be re-run any time.
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$dataDir = Join-Path $root "data"
$assetDir = Join-Path $root "assets"
$utf8 = New-Object Text.UTF8Encoding($false)

function Get-Ext($url, $contentType) {
    $path = ([Uri]$url).AbsolutePath
    $ext = [IO.Path]::GetExtension($path)
    if ($ext) { return $ext.ToLower() }
    switch -Regex ($contentType) {
        "png" { return ".png" }
        "jpeg|jpg" { return ".jpg" }
        "gif" { return ".gif" }
        "webp" { return ".webp" }
        "svg" { return ".svg" }
        default { return ".jpg" }
    }
}

function Read-Json($name) {
    $text = [IO.File]::ReadAllText((Join-Path $dataDir $name), $utf8)
    return ($text | ConvertFrom-Json).result
}

$manifest = New-Object System.Collections.Generic.List[object]
$seen = @{}
$newCount = 0
$skipCount = 0
$failCount = 0

function Save-Image($url, $folder, $prefix, $index, $title) {
    if (-not $url) { return }
    $url = $url -replace "^//", "https://"
    $dir = Join-Path $assetDir $folder
    New-Item -ItemType Directory -Force -Path $dir | Out-Null

    $candidates = @(".jpg", ".png", ".gif", ".webp", ".svg", ".jpeg")
    $existing = $null
    foreach ($e in $candidates) {
        $p = Join-Path $dir ("{0}-{1}{2}" -f $prefix, $index, $e)
        if ((Test-Path -LiteralPath $p) -and ((Get-Item -LiteralPath $p).Length -gt 0)) { $existing = $p; break }
    }

    if ($script:seen.ContainsKey($url)) {
        $manifest.Add([pscustomobject]@{ section=$folder; index=$index; title=$title; localFile=$script:seen[$url]; sourceUrl=$url; status="duplicate" })
        return
    }

    if ($existing) {
        $rel = "assets/$folder/" + (Split-Path $existing -Leaf)
        $script:seen[$url] = $rel
        $script:skipCount++
        $manifest.Add([pscustomobject]@{ section=$folder; index=$index; title=$title; localFile=$rel; sourceUrl=$url; status="already-on-disk" })
        return
    }

    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try {
            $resp = Invoke-WebRequest $url -UseBasicParsing -TimeoutSec 25
            if ($resp.Content.Length -le 0) { throw "empty body" }
            $ext = Get-Ext $url $resp.Headers["Content-Type"]
            $fileName = "{0}-{1}{2}" -f $prefix, $index, $ext
            $out = Join-Path $dir $fileName
            [IO.File]::WriteAllBytes($out, $resp.Content)
            $rel = "assets/$folder/$fileName"
            $script:seen[$url] = $rel
            $script:newCount++
            $manifest.Add([pscustomobject]@{ section=$folder; index=$index; title=$title; localFile=$rel; sourceUrl=$url; status="downloaded" })
            Write-Host ("OK   {0}/{1}  ({2:N0} KB)  <- {3}" -f $folder, $fileName, ($resp.Content.Length/1KB), $title)
            break
        } catch {
            if ($attempt -eq 3) {
                $script:failCount++
                $script:manifest.Add([pscustomobject]@{ section=$folder; index=$index; title=$title; localFile=""; sourceUrl=$url; status="FAIL: $($_.Exception.Message)" })
                Write-Warning ("ERR  {0}  ({1})" -f $url, $_.Exception.Message)
            } else {
                Start-Sleep -Milliseconds (300 * $attempt)
            }
        }
    }
}

# 1. banner
$i = 1
foreach ($b in (Read-Json "home_banner.json")) { Save-Image $b.imgUrl "banner" "banner" $i $b.hrefUrl; $i++ }

# 2. new goods
$i = 1
foreach ($g in (Read-Json "home_new.json")) { Save-Image $g.picture "new-goods" "new" $i $g.name; $i++ }

# 3. hot entries
$i = 1
foreach ($h in (Read-Json "home_hot.json")) { Save-Image $h.picture "hot-entry" "hot" $i $h.title; $i++ }

# 4. brands
$i = 1
foreach ($b in (Read-Json "home_brand.json")) { Save-Image $b.logo "brand" "brand" $i $b.name; $i++ }

# 5. specials
$i = 1
foreach ($s in (Read-Json "home_special.json")) { Save-Image $s.cover "special" "special" $i $s.title; $i++ }

# 6. categories and floor goods
foreach ($c in (Read-Json "home_category_head.json")) {
    $safe = ($c.name -replace '[\\/:*?"<>|]', '')
    Save-Image $c.picture "category/$safe" "cat-icon" 1 $c.name
    $j = 1
    foreach ($sub in $c.children) { Save-Image $sub.picture "category/$safe/sub" "sub" $j $sub.name; $j++ }
    $k = 1
    foreach ($g in $c.goods) { Save-Image $g.picture "category/$safe/goods" "goods" $k $g.name; $k++ }
}

$csv = Join-Path $assetDir "manifest.csv"
$manifest | Export-Csv -Path $csv -NoTypeInformation -Encoding utf8BOM
Write-Host ""
Write-Host ("Done. new={0}  skipped={1}  failed={2}  total-records={3}" -f $newCount, $skipCount, $failCount, $manifest.Count)
