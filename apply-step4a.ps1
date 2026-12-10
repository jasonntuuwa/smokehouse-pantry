# apply-step4a.ps1 - mobile bottom nav + toast messages (run from the smokehouse-pantry folder)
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

# 1. js/Toast.mjs
$toast = @'
// Small slide-in messages ("toasts"). Usage: showToast('Added to cart')
const container = document.createElement('div');
container.className = 'toast-container';
container.setAttribute('popover', 'manual'); // popover layer keeps toasts above open dialogs
container.setAttribute('role', 'status');
container.setAttribute('aria-live', 'polite');
document.body.append(container);

export function showToast(message, duration = 2800) {
  const toast = document.createElement('div');
  toast.className = 'toast';
  toast.textContent = message;
  container.append(toast);

  try {
    // re-open the popover so the toast sits above any dialog opened since the last one
    if (container.matches(':popover-open')) container.hidePopover();
    container.showPopover();
  } catch {
    /* older browsers: toast still shows as a normal fixed element */
  }

  setTimeout(() => {
    toast.classList.add('hide');
    setTimeout(() => toast.remove(), 400); // after the fade-out animation
  }, duration);
}
'@
[IO.File]::WriteAllText("$PWD\js\Toast.mjs", $toast, $utf8)

# 2. index.html: mobile bottom navigation (HTML entities keep this file ASCII-safe)
if (-not (Has "index.html" 'class="bottom-nav"')) {
  $nav = @'
<nav class="bottom-nav" aria-label="Mobile navigation">
    <button type="button" class="nav-btn active" data-view="explore"><span aria-hidden="true">&#128293;</span>Explore</button>
    <button type="button" class="nav-btn" data-view="planner"><span aria-hidden="true">&#128197;</span>Plan</button>
    <button type="button" class="nav-btn" data-view="news"><span aria-hidden="true">&#128240;</span>News</button>
    <button type="button" class="nav-btn" data-view="shop"><span aria-hidden="true">&#128717;</span>Shop</button>
  </nav>

  
'@
  Patch "index.html" '<footer class="site-footer">' ($nav + '<footer class="site-footer">')
}

# 3. main.mjs: nav sync, Plan tab scrolls to the sidebar, cart toast
if (-not (Has "js\main.mjs" 'showToast')) {
  Patch "js\main.mjs" "import NewsFeed from './NewsFeed.mjs';" "import NewsFeed from './NewsFeed.mjs';`nimport { showToast } from './Toast.mjs';"

  $sync = @'
const view = btn.dataset.view;
    // keep the top nav and the mobile bottom nav highlighted together
    document.querySelectorAll(`.nav-btn[data-view="${view}"]`).forEach((b) => b.classList.add('active'));
'@
  Patch "js\main.mjs" "const view = btn.dataset.view;" $sync.TrimEnd()

  $plan = @'
showStatus('');
        document.querySelector('.sidebar').scrollIntoView({ behavior: 'smooth' }); // jump to planner and shopping list
'@
  Patch "js\main.mjs" "showStatus('Weekly Planner view active in sidebar.');" $plan.TrimEnd()

  $cartToast = @'
store.add(btn.dataset.id);
  showToast(`Added "${btn.closest('.card').querySelector('.card-title').textContent}" to cart`);
'@
  Patch "js\main.mjs" "store.add(btn.dataset.id);" $cartToast.TrimEnd()
}

# 4. PlannerController: toast when a meal is planned
if (-not (Has "js\PlannerController.mjs" 'showToast')) {
  Patch "js\PlannerController.mjs" "const DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];" "import { showToast } from './Toast.mjs';`n`nconst DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];"
  $assign = @'
this.storage.setMealForDay(day, { id: meal.id, title: meal.title });
    showToast(`Planned "${meal.title}" for ${day}`);
'@
  Patch "js\PlannerController.mjs" "this.storage.setMealForDay(day, { id: meal.id, title: meal.title });" $assign.TrimEnd()
}

# 5. NewsFeed: toast when saving or removing an article
if (-not (Has "js\NewsFeed.mjs" 'showToast')) {
  Patch "js\NewsFeed.mjs" "// Keeps articles that actually mention barbecue-style cooking" "import { showToast } from './Toast.mjs';`n`n// Keeps articles that actually mention barbecue-style cooking"
  $save = @'
const nowSaved = this.storage.toggleSavedArticle(article);
      showToast(nowSaved ? 'Saved to reading list' : 'Removed from reading list');
'@
  Patch "js\NewsFeed.mjs" "this.storage.toggleSavedArticle(article);" $save.TrimEnd()
}

# 6. RecipeModal: toast when toggling a favorite
if (-not (Has "js\RecipeModal.mjs" 'showToast')) {
  Patch "js\RecipeModal.mjs" "// Small helper: builds an element safely (textContent, no innerHTML)" "import { showToast } from './Toast.mjs';`n`n// Small helper: builds an element safely (textContent, no innerHTML)"
  $fav = @'
const favs = this.storage.toggleFavorite(meal.idMeal);
      showToast(favs.includes(meal.idMeal) ? 'Added to favorites' : 'Removed from favorites');
'@
  Patch "js\RecipeModal.mjs" "this.storage.toggleFavorite(meal.idMeal);" $fav.TrimEnd()
}

# 7. styles.css
if (-not (Has "css\styles.css" 'bottom-nav')) {
  $add = @'

/* Mobile bottom navigation */
.bottom-nav { display: none; }
@media (max-width: 767px) {
  .primary-nav { display: none; }
  body { padding-bottom: calc(4.5rem + env(safe-area-inset-bottom, 0px)); }
  .bottom-nav {
    position: fixed; left: 0; right: 0; bottom: 0; z-index: 150;
    display: grid; grid-template-columns: repeat(4, 1fr);
    background: var(--bg-surface); border-top: 1px solid var(--border-subtle);
    padding-bottom: env(safe-area-inset-bottom, 0px);
  }
  .bottom-nav .nav-btn {
    display: flex; flex-direction: column; align-items: center; gap: 0.15rem;
    border: 0; border-radius: 0; padding: 0.7rem 0.25rem; font-size: 0.8rem;
  }
}

/* Toast messages */
.toast-container {
  position: fixed; inset: auto 1rem 1.5rem auto; margin: 0; padding: 0;
  border: 0; background: transparent; overflow: visible;
  display: flex; flex-direction: column; gap: 0.5rem; align-items: flex-end;
}
@media (max-width: 767px) { .toast-container { inset: auto 1rem 5.5rem 1rem; align-items: stretch; } }
.toast {
  background: var(--bg-surface); color: var(--text-primary);
  border: 1px solid var(--border-subtle); border-left: 4px solid var(--accent-gold);
  border-radius: 6px; padding: 0.65rem 1rem; max-width: 340px;
  animation: toastIn 0.3s ease forwards;
}
.toast.hide { animation: toastOut 0.35s ease forwards; }
@keyframes toastIn { from { opacity: 0; transform: translateX(30px); } to { opacity: 1; transform: none; } }
@keyframes toastOut { from { opacity: 1; } to { opacity: 0; transform: translateX(30px); } }
'@
  [IO.File]::WriteAllText("$PWD\css\styles.css", ([IO.File]::ReadAllText("$PWD\css\styles.css")) + $add, $utf8)
  Write-Host "patched  css\styles.css"
}

# 8. Commit and push
git add .
git commit -m "Add mobile bottom nav and toast messages"
git push
