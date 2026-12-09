# apply-step1.ps1 - shopping list upgrades (run from the smokehouse-pantry folder)
$utf8 = New-Object System.Text.UTF8Encoding($false)

# 1. js/PlannerController.mjs
$planner = @'
const DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

// Builds an element safely (textContent, no innerHTML)
function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

export default class PlannerController {
  constructor(api, storage) {
    this.api = api;
    this.storage = storage;
    this.planList = document.getElementById('meal-plan-list');
    this.shopList = document.getElementById('shopping-list');
    this.shopCount = document.getElementById('shopping-count');
    this.addForm = document.getElementById('shopping-add-form');
    this.addInput = document.getElementById('shopping-add-input');
    this.clearBtn = document.getElementById('shopping-clear-btn');
    this.picker = document.getElementById('day-picker');
    this.pickerTitle = document.getElementById('day-picker-title');
    this.pickerDays = document.getElementById('day-picker-days');
    this.ingredientCache = new Map(); // mealId -> ingredient list, avoids repeat fetches
    this.refreshToken = 0;            // ignores outdated async refreshes

    // backdrop click or Cancel closes the day picker
    this.picker.addEventListener('click', (e) => {
      if (e.target === this.picker || e.target.closest('#day-picker-cancel')) this.picker.close();
    });

    // one listener handles every remove button in the sidebar
    this.planList.addEventListener('click', (e) => {
      const btn = e.target.closest('.remove-day-btn');
      if (btn) this.removeDay(btn.dataset.day);
    });

    // check or uncheck a shopping item
    this.shopList.addEventListener('change', (e) => {
      const box = e.target.closest('.shop-check');
      if (box) this.toggleItem(box.dataset.key, box.checked);
    });

    // add your own item
    this.addForm.addEventListener('submit', (e) => {
      e.preventDefault();
      this.addCustomItem(this.addInput.value);
      this.addForm.reset();
    });

    // clear purchased (checked) items
    this.clearBtn.addEventListener('click', () => this.clearPurchased());

    this.renderPlan();
    this.renderShoppingList(this.loadItems());
    this.refreshShoppingList(); // rebuild from saved plan on page load
  }

  // ---- Shopping list data: [{ key, text, checked, custom, hidden }] ----
  loadItems() {
    const saved = this.storage.getShoppingList();
    return saved
      .map((item) => {
        if (typeof item === 'string') { // old format from the earlier version
          return { key: item.toLowerCase(), text: item, checked: false, custom: false, hidden: false };
        }
        return item;
      })
      .filter((item) => item && item.text);
  }

  saveAndRender(items) {
    this.storage.saveShoppingList(items);
    this.renderShoppingList(items);
  }

  toggleItem(key, checked) {
    const items = this.loadItems();
    const item = items.find((i) => i.key === key);
    if (!item) return;
    item.checked = checked;
    this.saveAndRender(items);
  }

  addCustomItem(text) {
    const clean = text.trim();
    if (!clean) return;
    const items = this.loadItems();
    items.push({ key: `custom:${Date.now()}`, text: clean, checked: false, custom: true, hidden: false });
    this.saveAndRender(items);
  }

  // Checked custom items are deleted; checked meal items are hidden (they would
  // otherwise reappear on the next refresh because the meal is still planned)
  clearPurchased() {
    const items = this.loadItems()
      .filter((i) => !(i.checked && i.custom))
      .map((i) => (i.checked && !i.custom ? { ...i, hidden: true } : i));
    this.saveAndRender(items);
  }

  // Called when "+ Plan" is clicked: meal = { id, title }
  openPicker(meal) {
    const plan = this.storage.getMealPlan();
    this.pickerTitle.textContent = `Plan "${meal.title}" for:`;
    this.pickerDays.replaceChildren();
    DAYS.forEach((day) => {
      const label = plan[day] ? `${day} (replace)` : day;
      const btn = el('button', 'btn-secondary day-option', label);
      btn.addEventListener('click', () => {
        this.assign(day, meal);
        this.picker.close();
      });
      this.pickerDays.append(btn);
    });
    this.picker.showModal();
  }

  assign(day, meal) {
    this.storage.setMealForDay(day, { id: meal.id, title: meal.title });
    this.renderPlan();
    this.refreshShoppingList();
  }

  removeDay(day) {
    this.storage.clearDay(day);
    this.renderPlan();
    this.refreshShoppingList();
  }

  renderPlan() {
    const plan = this.storage.getMealPlan();
    this.planList.replaceChildren();
    DAYS.forEach((day) => {
      const li = el('li');
      li.append(el('strong', '', `${day}:`));
      li.append(el('span', plan[day] ? 'plan-meal' : 'muted', plan[day] ? plan[day].title : 'Empty'));
      if (plan[day]) {
        const btn = el('button', 'remove-day-btn', '\u2715');
        btn.dataset.day = day;
        btn.setAttribute('aria-label', `Remove ${day} meal`);
        li.append(btn);
      }
      this.planList.append(li);
    });
  }

  // TheMealDB stores ingredients as strIngredient1..20 and strMeasure1..20
  async getIngredients(id) {
    if (this.ingredientCache.has(id)) return this.ingredientCache.get(id);
    const meal = await this.api.getMealById(id);
    const list = [];
    if (meal) {
      for (let i = 1; i <= 20; i++) {
        const name = (meal[`strIngredient${i}`] || '').trim();
        if (name) list.push({ name, measure: (meal[`strMeasure${i}`] || '').trim() });
      }
    }
    this.ingredientCache.set(id, list);
    return list;
  }

  // Rebuild meal items from the plan (merging duplicates), keeping checked/hidden
  // state and all custom items
  async refreshShoppingList() {
    const token = ++this.refreshToken;
    const plan = this.storage.getMealPlan();
    const ids = [...new Set(Object.values(plan).map((m) => m.id))];
    const results = await Promise.allSettled(ids.map((id) => this.getIngredients(id)));
    if (token !== this.refreshToken) return; // a newer refresh started, skip this one

    const byId = new Map();
    ids.forEach((id, i) => {
      if (results[i].status === 'fulfilled') byId.set(id, results[i].value);
    });

    const merged = new Map(); // lowercase ingredient name -> { name, measures[] }
    Object.values(plan).forEach((meal) => {
      (byId.get(meal.id) || []).forEach((ing) => {
        const key = ing.name.toLowerCase();
        const entry = merged.get(key) || { name: ing.name, measures: [] };
        if (ing.measure) entry.measures.push(ing.measure);
        merged.set(key, entry);
      });
    });

    const previous = this.loadItems();
    const prevByKey = new Map(previous.filter((i) => !i.custom).map((i) => [i.key, i]));
    const custom = previous.filter((i) => i.custom);

    const auto = [...merged.entries()]
      .map(([key, e]) => ({
        key,
        text: e.measures.length ? `${e.measures.join(' + ')} ${e.name}` : e.name,
        checked: prevByKey.get(key)?.checked || false,
        hidden: prevByKey.get(key)?.hidden || false,
        custom: false
      }))
      .sort((a, b) => a.text.localeCompare(b.text));

    this.saveAndRender([...auto, ...custom]);
  }

  renderShoppingList(items) {
    const visible = items.filter((i) => !i.hidden);
    this.shopCount.textContent = visible.filter((i) => !i.checked).length; // items still to buy
    this.shopList.replaceChildren();
    if (!visible.length) {
      this.shopList.append(el('li', 'muted', 'Add meals to generate your grocery list.'));
      return;
    }
    visible.forEach((item) => {
      const li = el('li', item.checked ? 'shop-item checked' : 'shop-item');
      const label = el('label', 'shop-label');
      const box = el('input', 'shop-check');
      box.type = 'checkbox';
      box.checked = item.checked;
      box.dataset.key = item.key;
      label.append(box, el('span', '', item.text));
      li.append(label);
      this.shopList.append(li);
    });
  }
}
'@
[IO.File]::WriteAllText("$PWD\js\PlannerController.mjs", $planner, $utf8)

# 2. index.html: add the add-item form and clear button under the shopping list
$p = "$PWD\index.html"
$t = [IO.File]::ReadAllText($p)
if ($t -notmatch 'shopping-add-form') {
  $extra = @'

        <form id="shopping-add-form" class="shopping-add">
          <label for="shopping-add-input" class="visually-hidden">Add your own item</label>
          <input id="shopping-add-input" type="text" placeholder="Add your own item" maxlength="60" required>
          <button type="submit" class="btn-secondary">Add</button>
        </form>
        <button type="button" id="shopping-clear-btn" class="btn-secondary shopping-clear">Clear purchased</button>
'@
  $evaluator = [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $m.Value + $extra }
  $t2 = [regex]::Replace($t, '<ul id="shopping-list"[^>]*>.*?</ul>', $evaluator, [System.Text.RegularExpressions.RegexOptions]::Singleline)
  if ($t2 -ne $t) { [IO.File]::WriteAllText($p, $t2, $utf8) } else { Write-Host "index.html: shopping-list block not found, tell me" }
}

# 3. css/styles.css
$p = "$PWD\css\styles.css"
$t = [IO.File]::ReadAllText($p)
if ($t -notmatch 'shopping-add') {
  $css = @'

/* Shopping list extras */
.shop-label { display: flex; align-items: center; gap: 0.5rem; cursor: pointer; }
.shop-item.checked span { text-decoration: line-through; color: var(--text-muted); }
.shopping-add { display: flex; gap: 0.5rem; margin-top: 0.75rem; }
.shopping-add input {
  flex: 1; min-width: 0; padding: 0.45rem 0.6rem;
  background: var(--bg-primary); color: var(--text-primary);
  border: 1px solid var(--border-subtle); border-radius: 6px;
}
.shopping-clear { margin-top: 0.6rem; width: 100%; }
'@
  [IO.File]::WriteAllText($p, $t + $css, $utf8)
}

# 4. Commit and push
git add .
git commit -m "Shopping list: check off, add custom items, clear purchased"
git push
