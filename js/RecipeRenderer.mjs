
function escapeHtml(value = '') {
    return String(value)
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&#39;');
}


export default class RecipeRenderer {
    constructor(gridElement, templateElement) {
        this.grid = gridElement;
        this.template = templateElement;
    }

    renderRecipes(meals, categoryLabel = 'Featured BBQ') {
        this.grid.innerHTML = '';
        if (!meals.length) {
            this.grid.innerHTML = '<p class="muted">No recipes found. Try another search term!</p>';
            return;
        }

        meals.forEach((meal) => {
            const clone = this.template.content.cloneNode(true);
            const img = clone.querySelector('.card-img');
            img.src = `${meal.strMealThumb}/medium`; // 300px version keeps page weight low
            img.alt = meal.strMeal;

            clone.querySelector('.badge').textContent = meal.strCategory || categoryLabel;
            clone.querySelector('.card-title').textContent = meal.strMeal;
            clone.querySelector('.view-recipe-btn').dataset.id = meal.idMeal;
            clone.querySelector('.add-plan-btn').dataset.id = meal.idMeal;
            clone.querySelector('.add-plan-btn').dataset.title = meal.strMeal;

            this.grid.appendChild(clone);
        });
    }

    renderProducts(products) {
        this.grid.innerHTML = '';
        products.forEach((item) => {
            const card = document.createElement('article');
            card.className = 'card';
            card.innerHTML = `
        <img class="card-img" src="${escapeHtml(item.image)}" alt="${escapeHtml(item.title)}" loading="lazy">
        <div class="card-body">
          <span class="badge">${escapeHtml(item.season)} &bull; ${escapeHtml(item.format)}</span>
          <h3 class="card-title">${escapeHtml(item.title)}</h3>
          <p class="muted">${escapeHtml(item.description)}</p>
          <strong>$${item.price.toFixed(2)}</strong>
          <div class="card-actions">
            <button class="btn-primary add-cart-btn" data-id="${escapeHtml(item.id)}">Add to Cart</button>
          </div>
        </div>
      `;
            this.grid.appendChild(card);
        });
    }
}