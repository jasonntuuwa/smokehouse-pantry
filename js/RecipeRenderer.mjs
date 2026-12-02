
function escapeHtml(value = '') {
    return String(value)
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&#39;');
}


function stripTags(value = '') {
    return String(value).replace(/<[^>]*>/g, '');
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
            img.src = meal.strMealThumb;
            img.alt = meal.strMeal;

            clone.querySelector('.badge').textContent = meal.strCategory || categoryLabel;
            clone.querySelector('.card-title').textContent = meal.strMeal;
            clone.querySelector('.view-recipe-btn').dataset.id = meal.idMeal;
            clone.querySelector('.add-plan-btn').dataset.id = meal.idMeal;
            clone.querySelector('.add-plan-btn').dataset.title = meal.strMeal;

            this.grid.appendChild(clone);
        });
    }

    renderNews(articles) {
        this.grid.innerHTML = '';
        if (!articles.length) {
            this.grid.innerHTML = '<p class="muted">No grilling articles available right now.</p>';
            return;
        }

        articles.forEach((article) => {
            const card = document.createElement('article');
            card.className = 'card';
            const thumb = article.fields?.thumbnail || 'images/placeholder.svg'; // local fallback image
            const summary = stripTags(article.fields?.trailText) || 'Read the latest outdoor cooking and grilling guide.';

            card.innerHTML = `
        <img class="card-img" src="${escapeHtml(thumb)}" alt="${escapeHtml(article.webTitle)}" loading="lazy">
        <div class="card-body">
          <span class="badge">Pitmaster News</span>
          <h3 class="card-title">${escapeHtml(article.webTitle)}</h3>
          <p class="muted">${escapeHtml(summary)}</p>
          <div class="card-actions">
            <a class="btn-secondary" href="${escapeHtml(article.webUrl)}" target="_blank" rel="noopener">Read Article</a>
          </div>
        </div>
      `;
            this.grid.appendChild(card);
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