# apply-chef-hat.ps1 - chef hat tab icon and header logo (run from the smokehouse-pantry folder)
$utf8 = New-Object System.Text.UTF8Encoding($false)

# 1. images/chef-hat.svg
$svg = @'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">
  <!-- outline layer: shapes drawn with a thick orange stroke -->
  <g fill="#C2410C" stroke="#C2410C" stroke-width="6" stroke-linejoin="round">
    <circle cx="19" cy="27" r="11"/>
    <circle cx="45" cy="27" r="11"/>
    <circle cx="32" cy="19" r="13"/>
    <rect x="17" y="34" width="30" height="20" rx="3"/>
  </g>
  <!-- white layer on top hides the inner outlines -->
  <g fill="#F8F9FA">
    <circle cx="19" cy="27" r="11"/>
    <circle cx="45" cy="27" r="11"/>
    <circle cx="32" cy="19" r="13"/>
    <rect x="17" y="34" width="30" height="20" rx="3"/>
  </g>
  <rect x="20" y="26" width="24" height="14" fill="#F8F9FA"/> <!-- fills the gap between the puffs -->
  <!-- hat band -->
  <rect x="17" y="46" width="30" height="8" rx="2" fill="#F29F05"/>
</svg>
'@
[IO.File]::WriteAllText("$PWD\images\chef-hat.svg", $svg, $utf8)

# 2. index.html: tab icon + header logo
$p = "$PWD\index.html"
$t = [IO.File]::ReadAllText($p)
$icon = '<link rel="icon" type="image/svg+xml" href="images/chef-hat.svg">'
if ($t.Contains('rel="icon"')) {
  $t = [regex]::Replace($t, '<link rel="icon"[^>]*>', $icon)   # replace the earlier emoji icon
} else {
  $t = $t.Replace('<link rel="stylesheet" href="css/styles.css">', $icon + "`n  " + '<link rel="stylesheet" href="css/styles.css">')
}
$logo = '<img src="images/chef-hat.svg" alt="" width="30" height="30">'
$t = [regex]::Replace($t, '(?s)(<span class="brand-icon"[^>]*>).*?(</span>)', ('${1}' + $logo + '${2}'))
[IO.File]::WriteAllText($p, $t, $utf8)

# 3. styles.css: keep the logo image aligned
$c = [IO.File]::ReadAllText("$PWD\css\styles.css")
if (-not $c.Contains('.brand-icon img')) {
  [IO.File]::WriteAllText("$PWD\css\styles.css", $c + "`n.brand-icon img { display: block; }`n", $utf8)
}

# 4. Commit and push
git add .
git commit -m "Add chef hat logo and favicon"
git push
