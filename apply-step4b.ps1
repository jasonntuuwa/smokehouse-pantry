# apply-step4b.ps1 - Favorites view (run from the smokehouse-pantry folder)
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
function Has($file, $text) { return ([IO.File]::ReadAllText("$PWD\$file")).Contains($text) }

# 1. index.html: Favorites button next to the BBQ style pills
if (-not (Has "index.html" 'id="favorites-btn"')) {
  Patch "index.html" '<button class="pill" data-bbq="fish">Smoked &amp; Grilled Fish</button>' ('<button class="pill" data-bbq="fish">Smoked &amp; Grilled Fish</button>' + "`n          " + '<button type="button" id="favorites-btn" class="news-pill favorites-btn">&#9733; Favorites (<span id="favorites-count">0</span>)</button>')
}

# 2. main.mjs
if (-not (Has "js\main.mjs" 'favorites-btn')) {
  Patch "js\main.mjs" "async function loadBbqStyle(style = 'all') {" "async function loadBbqStyle(style = 'all') {`n  document.getElementById('favorites-btn')?.classList.remove('active'); // leaving the favorites view"
  Patch "js\main.mjs" "if (!query) return;" "if (!query) return;`n  document.getElementById('favorites-btn')?.classList.remove('active');"

  $tail = @'
// ---- Favorites view ----
const favoritesBtn = document.getElementById('favorites-btn');
const favoritesCount = document.getElementById('favorites-count');

function updateFavoritesCount() {
  favoritesCount.textContent = storage.getFavorites().length;
}

async function loadFavorites() {
  const ids = storage.getFavorites();
  updateFavoritesCount();
  document.querySelectorAll('.pill').forEach((btn) => btn.classList.remove('active'));
  favoritesBtn.classList.add('active');

  if (!ids.length) {
    const msg = document.createElement('p');
    msg.className = 'muted';
    msg.textContent = 'No favorites yet. Open a recipe and click "Favorite".';
    grid.replaceChildren(msg);
    showStatus('');
    return;
  }

  try {
    showStatus('Loading favorites...');
    const results = await Promise.allSettled(ids.map((id) => api.getMealById(id)));
    const meals = results.filter((r) => r.status === 'fulfilled' && r.value).map((r) => r.value);
    if (!favoritesBtn.classList.contains('active')) return; // user already left the favorites view
    renderer.renderRecipes(meals, 'Favorite');
    showStatus('');
  } catch (err) {
    showStatus(err.message);
  }
}

favoritesBtn.addEventListener('click', loadFavorites);

// when the recipe window closes, refresh the count (and the list if a favorite was removed)
document.getElementById('recipe-modal').addEventListener('close', () => {
  updateFavoritesCount();
  if (favoritesBtn.classList.contains('active')) loadFavorites();
});

updateFavoritesCount();
'@
  $main = [IO.File]::ReadAllText("$PWD\js\main.mjs")
  [IO.File]::WriteAllText("$PWD\js\main.mjs", $main.TrimEnd() + "`n`n" + $tail, $utf8)
  Write-Host "patched  js\main.mjs (favorites view)"
}

# 3. styles.css
if (-not (Has "css\styles.css" 'favorites-btn')) {
  $add = @'

/* Favorites button */
.favorites-btn { border-color: var(--accent-gold); color: var(--accent-gold); }
.favorites-btn.active, .favorites-btn:hover { color: #fff; }
'@
  [IO.File]::WriteAllText("$PWD\css\styles.css", ([IO.File]::ReadAllText("$PWD\css\styles.css")) + $add, $utf8)
  Write-Host "patched  css\styles.css"
}

# 4. Commit and push
git add .
git commit -m "Add Favorites view"
git push
