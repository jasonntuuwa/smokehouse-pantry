# apply-step5b.ps1 - accessibility fixes from the WAVE report (run from the smokehouse-pantry folder)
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

# 1. index.html: skip link, page-level h1, working brand link target
if (-not (Has "index.html" 'id="main-content"')) {
  Patch "index.html" '<body>' ('<body>' + "`n  " + '<a class="skip-link" href="#main-content">Skip to main content</a>')
  Patch "index.html" '<a href="#explore" class="brand"' '<a href="#main-content" class="brand"'
  Patch "index.html" '<main class="app-layout">' ('<main id="main-content" class="app-layout" tabindex="-1">' + "`n    " + '<h1 class="visually-hidden">Smokehouse Pantry: Backyard BBQ Recipes and Meal Planner</h1>')
}

# 2. styles.css: contrast fixes, skip link, reduced motion
if (-not (Has "css\styles.css" 'accent-ember-strong')) {
  $add = @'

/* Accessibility fixes (WAVE contrast errors) */
:root { --accent-ember-strong: #C2410C; } /* darker orange: white text passes 4.5:1 */
.nav-btn.active, .pill.active, .nav-btn:hover, .pill:hover,
.news-pill.active, .news-pill:hover, .btn-primary {
  background-color: var(--accent-ember-strong);
  border-color: var(--accent-ember-strong);
}
.nutri-a { background: #17743f; }
.nutri-d { background: #f28c28; color: #111; }
::placeholder { color: var(--text-muted); opacity: 1; }

/* Skip link: hidden until it gets keyboard focus */
.skip-link { position: absolute; left: -999px; top: 0; }
.skip-link:focus {
  left: 1rem; top: 1rem; z-index: 300;
  background: var(--bg-surface); color: var(--text-primary);
  padding: 0.5rem 1rem; border: 2px solid var(--accent-gold); border-radius: 6px;
}

/* Respect the "reduce motion" setting */
@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after {
    animation-duration: 0.01ms !important;
    animation-iteration-count: 1 !important;
    transition-duration: 0.01ms !important;
    scroll-behavior: auto !important;
  }
}
'@
  [IO.File]::WriteAllText("$PWD\css\styles.css", ([IO.File]::ReadAllText("$PWD\css\styles.css")) + $add, $utf8)
  Write-Host "patched  css\styles.css"
}

# 3. Commit and push
git add .
git commit -m "Accessibility fixes: contrast, h1, skip link, reduced motion"
git push
