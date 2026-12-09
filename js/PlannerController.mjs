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

    this.renderPlan();
    this.renderShoppingList(this.storage.getShoppingList());
    this.refreshShoppingList(); // rebuild from saved plan on page load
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

  // Rebuild the shopping list from every planned meal, merging duplicate ingredients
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

    const items = [...merged.values()]
      .map((e) => (e.measures.length ? `${e.measures.join(' + ')} ${e.name}` : e.name))
      .sort((a, b) => a.localeCompare(b));

    this.storage.saveShoppingList(items);
    this.renderShoppingList(items);
  }

  renderShoppingList(items) {
    this.shopCount.textContent = items.length;
    this.shopList.replaceChildren();
    if (!items.length) {
      this.shopList.append(el('li', 'muted', 'Add meals to generate your grocery list.'));
      return;
    }
    items.forEach((item) => this.shopList.append(el('li', '', item)));
  }
}