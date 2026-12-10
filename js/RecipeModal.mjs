import { showToast } from './Toast.mjs';

// Small helper: builds an element safely (textContent, no innerHTML)
function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

export default class RecipeModal {
  constructor(api, storage) {
    this.api = api;
    this.storage = storage;
    this.dialog = document.getElementById('recipe-modal');
    this.body = document.getElementById('recipe-modal-body');
    // clicking the dark backdrop closes the dialog
    this.dialog.addEventListener('click', (e) => {
      if (e.target === this.dialog) this.dialog.close();
    });
  }

  async open(id) {
    this.body.replaceChildren(el('p', 'muted', 'Loading recipe...'));
    this.dialog.showModal();
    try {
      const meal = await this.api.getMealById(id);
      if (!meal) throw new Error('Recipe not found');
      this.render(meal);
    } catch (err) {
      this.body.replaceChildren(el('p', 'muted', err.message));
    }
  }

  // TheMealDB stores ingredients as strIngredient1..20 and strMeasure1..20
  getIngredients(meal) {
    const list = [];
    for (let i = 1; i <= 20; i++) {
      const name = (meal[`strIngredient${i}`] || '').trim();
      if (name) list.push({ name, measure: (meal[`strMeasure${i}`] || '').trim() });
    }
    return list;
  }

  // Split instructions into steps (by line; fall back to sentences)
  getSteps(meal) {
    const text = (meal.strInstructions || '').replace(/\r/g, '');
    // remove "STEP 1", "Step 2:" labels anywhere, replacing each with a line break
    const cleaned = text.replace(/\s*\bstep\s*\d+\s*[:.-]?\s*/gi, '\n');
    const clean = (s) => s.trim().replace(/^\d+\s*[.):-]\s+/, ''); // strip leading "1. " numbering
    const keep = (s) => s.length > 3 && !/^\d+$/.test(s);          // drop empty or tiny fragments

    let steps = cleaned.split('\n').map(clean).filter(keep);
    if (steps.length < 3) {
      // one big paragraph: split into sentences instead
      steps = cleaned.split(/(?<=[.!?])\s+/).map(clean).filter(keep);
    }
    return steps;
  }

  render(meal) {
    const root = document.createDocumentFragment();

    // Header: title, favorite toggle, close
    const header = el('div', 'modal-header');
    header.append(el('h2', '', meal.strMeal));
    const favBtn = el('button', 'btn-secondary', '');
    const updateFav = () => {
      favBtn.textContent = this.storage.getFavorites().includes(meal.idMeal)
        ? '\u2605 Favorited'
        : '\u2606 Favorite';
    };
    updateFav();
    favBtn.addEventListener('click', () => {
      const favs = this.storage.toggleFavorite(meal.idMeal);
      showToast(favs.includes(meal.idMeal) ? 'Added to favorites' : 'Removed from favorites');
      updateFav();
    });
    const closeBtn = el('button', 'btn-secondary', 'Close');
    closeBtn.addEventListener('click', () => this.dialog.close());
    header.append(favBtn, closeBtn);
    root.append(header);

    const img = el('img', 'modal-img');
    img.src = `${meal.strMealThumb}/large`; // 500px version for the recipe window
    img.alt = meal.strMeal;
    root.append(img);

    // Ingredients with a slot for the Open Food Facts badges
    root.append(el('h3', '', 'Ingredients'));
    const ingList = el('ul', 'ingredient-list');
    const ingredients = this.getIngredients(meal);
    ingredients.forEach((ing) => {
      const li = el('li', '');
      li.append(el('span', '', `${ing.measure} ${ing.name}`.trim()));
      const badges = el('span', 'nutri-slot');
      li.append(badges);
      ingList.append(li);
      ing.slot = badges;
    });
    root.append(ingList);

    // Cooking steps as checkboxes
    root.append(el('h3', '', 'Cooking Steps'));
    const stepList = el('ol', 'step-list');
    this.getSteps(meal).forEach((step, i) => {
      const li = el('li', '');
      const label = el('label', '');
      const box = el('input', '');
      box.type = 'checkbox';
      box.id = `step-${i}`;
      label.append(box, document.createTextNode(` ${step}`));
      li.append(label);
      stepList.append(li);
    });
    root.append(stepList);

    // Notes: grill temperature, spice rub, free text (saved per recipe)
    root.append(el('h3', '', 'My Grill Notes'));
    const saved = this.storage.getNotes(meal.idMeal);
    const temp = this.field('Grill temperature (\u00B0F)', 'input', saved.temp);
    const rub = this.field('Spice rub', 'input', saved.rub);
    const text = this.field('Notes', 'textarea', saved.text);
    const saveBtn = el('button', 'btn-primary', 'Save Notes');
    const status = el('span', 'muted', '');
    saveBtn.addEventListener('click', () => {
      const ok = this.storage.saveNotes(meal.idMeal, {
        temp: temp.input.value,
        rub: rub.input.value,
        text: text.input.value
      });
      status.textContent = ok ? ' Saved!' : ' Could not save.';
    });
    root.append(temp.wrap, rub.wrap, text.wrap, saveBtn, status);

    this.body.replaceChildren(root);
    this.loadNutrition(ingredients.slice(0, 8)); // first 8 only, keeps API calls reasonable
  }

  // Builds a labeled input or textarea; returns the wrapper and the input
  field(labelText, tag, value) {
    const wrap = el('div', 'field');
    const label = el('label', '', labelText);
    const input = el(tag, '');
    input.value = value || '';
    label.append(input);
    wrap.append(label);
    return { wrap, input };
  }

  // Look up Nutri-Score and allergens per ingredient (Open Food Facts)
  async loadNutrition(ingredients) {
    await Promise.allSettled(
      ingredients.map(async (ing) => {
        ing.slot.textContent = ' ...';
        try {
          const products = await this.api.searchIngredientNutrition(ing.name);
          const match = products.find((p) => p.nutriscore_grade) || products[0];
          ing.slot.textContent = '';
          if (!match) return;

          const grade = (match.nutriscore_grade || '').toLowerCase();
          if (/^[a-e]$/.test(grade)) {
            ing.slot.append(el('span', `nutri-badge nutri-${grade}`, `Nutri-Score ${grade.toUpperCase()}`));
          }
          (match.allergens_tags || []).slice(0, 3).forEach((tag) => {
            ing.slot.append(el('span', 'allergen-badge', tag.replace(/^en:/, '')));
          });
        } catch {
          ing.slot.textContent = ''; // nutrition is optional, fail quietly
        }
      })
    );
  }
}