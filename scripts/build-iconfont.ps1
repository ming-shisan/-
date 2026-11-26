# Build local iconfont package: local @font-face + icon inventory md + preview html
$ErrorActionPreference = "Stop"
$dir = $PSScriptRoot | Split-Path -Parent | Join-Path -ChildPath "assets\iconfont"
$src = Join-Path $dir "iconfont.css"
$utf8 = New-Object Text.UTF8Encoding($false)
$text = [IO.File]::ReadAllText($src, $utf8)

# keep a pristine copy of the CDN version
$backup = Join-Path $dir "iconfont-cdn.css"
if (-not (Test-Path -LiteralPath $backup)) { [IO.File]::WriteAllText($backup, $text, $utf8) }

# 1. rewrite @font-face src to local files
$fontFace = @'
@font-face {
  font-family: "iconfont";
  src: url('iconfont.eot');
  src: url('iconfont.eot?#iefix') format('embedded-opentype'),
       url('iconfont.woff2') format('woff2'),
       url('iconfont.woff') format('woff'),
       url('iconfont.ttf') format('truetype'),
       url('iconfont.svg#iconfont') format('svg');
  font-display: block;
}
'@

$restStart = $text.IndexOf(".iconfont")
$rules = $text.Substring($restStart)
$localCss = $fontFace + "`r`n" + $rules
[IO.File]::WriteAllText((Join-Path $dir "iconfont.css"), $localCss, $utf8)
Write-Host "iconfont.css -> local font paths"

# 2. extract icon map
$map = [ordered]@{}
foreach ($m in [regex]::Matches($text, '\.(icon-[a-zA-Z0-9_-]+):before\s*\{\s*content:\s*"\\([0-9a-f]+)"')) {
    $map[$m.Groups[1].Value] = $m.Groups[2].Value
}
Write-Host ("icons found: {0}" -f $map.Count)

# 3. where the homepage uses each icon
$usage = @{
    "icon-user"        = "顶部导航：未登录时「请先登录」前的头像"
    "icon-phone"       = "顶部导航：手机版"
    "icon-search"      = "搜索框左侧放大镜"
    "icon-cart"        = "头部购物车图标"
    "icon-close-new"   = "购物车弹层：删除单件商品"
    "icon-kefu"        = "页脚：在线客服"
    "icon-question"    = "页脚：问题反馈"
    "icon-weixin"      = "页脚：公众号"
    "icon-weibo"       = "页脚：微博"
    "icon-footer01"    = "页脚标语：价格亲民"
    "icon-footer02"    = "页脚标语：物流快捷"
    "icon-footer03"    = "页脚标语：品质新鲜"
    "icon-dingwei"     = "最新专题卡片：地点标记"
    "icon-angle-left"  = "轮播图：上一张箭头"
    "icon-angle-right" = "轮播图：下一张箭头"
    "icon-hart1"       = "专题/商品卡片：点赞数"
    "icon-see"         = "专题/商品卡片：浏览数"
    "icon-message"     = "专题/商品卡片：评论数"
}

# 4. 图标清单.md
$sb = New-Object Text.StringBuilder
[void]$sb.AppendLine("# 小兔鲜儿首页 图标清单")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("字体来源：阿里图标库 `font_2143783_iq6z4ey5vu`（站点实际加载的那套），已本地化为 5 种格式。")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("- 字体族名：``iconfont``")
[void]$sb.AppendLine("- 用法：``<i class=`"iconfont icon-cart`"></i>``，字号用 ``font-size`` 控制，颜色用 ``color``")
[void]$sb.AppendLine("- 字体文件总大小：约 100 KB（5 个格式全给，实际只需 woff2 + ttf）")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("## 一、首页实际用到的 18 个图标")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("| 类名 | 码点 | 首页位置 |")
[void]$sb.AppendLine("| --- | --- | --- |")
foreach ($k in $usage.Keys) {
    if ($map.Contains($k)) {
        [void]$sb.AppendLine(("| ``{0}`` | ``\u{1}`` | {2} |" -f $k, $map[$k], $usage[$k]))
    }
}
$used = $usage.Keys
[void]$sb.AppendLine("")
[void]$sb.AppendLine("## 二、整套字体里的其他图标（备用，首页没用到）")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("| 类名 | 码点 |")
[void]$sb.AppendLine("| --- | --- |")
foreach ($k in $map.Keys) {
    if ($used -notcontains $k) {
        [void]$sb.AppendLine(("| ``{0}`` | ``\u{1}`` |" -f $k, $map[$k]))
    }
}
[void]$sb.AppendLine("")
[void]$sb.AppendLine("## 三、放回项目的位置")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("黑马 xtx-pc 项目里应放在 ``css/iconfont/`` 下，至少需要这 4 个文件：")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("- ``iconfont.css``  样式表（已改成引用本地字体）")
[void]$sb.AppendLine("- ``iconfont.woff2`` / ``iconfont.ttf``  字体")
[void]$sb.AppendLine("- （可选）``iconfont.woff``、``iconfont.svg``、``iconfont.eot`` 兼容老浏览器")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("然后 ``index.html`` 里链接到 ``./css/iconfont/iconfont.css``。注意路径：图标 css 在 ``css/iconfont/`` 里，不是直接放在 ``css/`` 下。")
[IO.File]::WriteAllText((Join-Path $dir "图标清单.md"), $sb.ToString(), $utf8)
Write-Host "图标清单.md done"

# 5. preview html
$rows = New-Object Text.StringBuilder
foreach ($k in $usage.Keys) {
    [void]$rows.AppendLine(('      <div class="cell hit"><i class="iconfont {0}"></i><span class="name">{0}</span><span class="code">\{1}</span></div>' -f $k, $map[$k]))
}
foreach ($k in $map.Keys) {
    if ($used -notcontains $k) {
        [void]$rows.AppendLine(('      <div class="cell"><i class="iconfont {0}"></i><span class="name">{0}</span><span class="code">\{1}</span></div>' -f $k, $map[$k]))
    }
}
$html = @"
<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<title>小兔鲜儿首页图标预览</title>
<link rel="stylesheet" href="iconfont.css">
<style>
  * { margin: 0; padding: 0; box-sizing: border-box; }
  body { font: 14px/1.6 "Microsoft YaHei", sans-serif; color: #333; padding: 30px 40px; background: #fff; }
  h2 { font-size: 20px; margin-bottom: 6px; }
  p.tip { color: #999; margin-bottom: 18px; }
  p.tip b { color: #e1251b; }
  .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(150px, 1fr)); gap: 12px; }
  .cell { border: 1px solid #eee; border-radius: 8px; padding: 14px 8px; text-align: center; display: flex; flex-direction: column; align-items: center; gap: 4px; }
  .cell.hit { border-color: #ffe0b2; background: #fffaf3; }
  .cell i { font-size: 28px; }
  .cell .name { font-size: 12px; color: #666; word-break: break-all; }
  .cell .code { font-size: 11px; color: #bbb; }
  .cell.hit .name { color: #e1251b; }
</style>
</head>
<body>
  <h2>小兔鲜儿首页图标（共 $(($map.Count)) 个）</h2>
  <p class="tip">橙色底 = 首页实际用到的 18 个；其余是同一套字体里的备用图标。用法：<b>&lt;i class="iconfont icon-cart"&gt;&lt;/i&gt;</b></p>
  <div class="grid">
$($rows.ToString())
  </div>
</body>
</html>
"@
[IO.File]::WriteAllText((Join-Path $dir "图标预览.html"), $html, $utf8)
Write-Host "图标预览.html done"
