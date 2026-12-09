# apply-step2b.ps1 - filter Pitmaster News to the Guardian Food section + barbecue keywords
$utf8 = New-Object System.Text.UTF8Encoding($false)

# Helper: replace one exact string in a file, and say whether it worked
function Patch($file, $old, $new) {
  $p = "$PWD\$file"
  $t = [IO.File]::ReadAllText($p)
  if ($t.Contains($old)) {
    [IO.File]::WriteAllText($p, $t.Replace($old, $new), $utf8)
    Write-Host "patched  $file"
  } else {
    Write-Host "NOT FOUND in $file : $old" -ForegroundColor Yellow
  }
}

# 1. ExternalServices: only search the Guardian Food section, fetch more results to filter from
Patch "js\ExternalServices.mjs" "q: query," "q: query,`n      section: 'food',   // Guardian Food section only"
Patch "js\ExternalServices.mjs" "'page-size': '8'," "'page-size': '30',"

# 2. NewsFeed: keyword relevance check
$relevant = @'
// Keeps articles that actually mention barbecue-style cooking
const RELEVANT = /barbecue|barbeque|bbq|grill|smok(e|ed|ing|y)|brisket|ribs|charcoal|skewer|kebab|pitmaster|steak|burger|sausage/i;

'@
Patch "js\NewsFeed.mjs" "// Topic name -> Guardian search query" ($relevant + "// Topic name -> Guardian search query")

$filter = @'
const all = raw.map((a) => this.normalize(a));
        const relevant = all.filter((a) => RELEVANT.test(`${a.title} ${a.summary}`));
        articles = (relevant.length >= 3 ? relevant : all).slice(0, 9); // fall back to Food section results
'@
Patch "js\NewsFeed.mjs" "articles = raw.map((a) => this.normalize(a));" $filter

# 3. Commit and push
git add .
git commit -m "Filter Pitmaster News to Food section and barbecue keywords"
git push
