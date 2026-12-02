import ExternalServices from './ExternalServices.mjs';
import RecipeRenderer from './RecipeRenderer.mjs';

const api = new ExternalServices('7d156fc4-ecdd-49c6-aaa6-f4f3945c38c0');
const grid = document.getElementById('content-grid');
const template = document.getElementById('recipe-card-template');
const statusBanner = document.getElementById('status-banner');
const renderer = new RecipeRenderer(grid, template);

function showStatus(message) {
    statusBanner.textContent = message;
    statusBanner.hidden = !message;
}

async function loadCategory(category) {
    try {
        showStatus(`Loading ${category} recipes...`);
        const meals = await api.filterMealsByCategory(category);
        renderer.renderRecipes(meals.slice(0, 12), category);
        showStatus('');
    } catch (err) {
        showStatus(err.message);
    }
}

document.getElementById('recipe-search-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    const query = document.getElementById('search-input').value.trim();
    if (!query) return;
    try {
        showStatus(`Searching for "${query}"...`);
        const meals = await api.searchMealsByName(query);
        renderer.renderRecipes(meals);
        showStatus('');
    } catch (err) {
        showStatus(err.message);
    }
});

document.querySelectorAll('.pill').forEach((pill) => {
    pill.addEventListener('click', () => {
        document.querySelectorAll('.pill').forEach((btn) => btn.classList.remove('active'));
        pill.classList.add('active');
        loadCategory(pill.dataset.category);
    });
});

document.querySelectorAll('.nav-btn').forEach((btn) => {
    btn.addEventListener('click', async () => {
        document.querySelectorAll('.nav-btn').forEach((b) => b.classList.remove('active'));
        btn.classList.add('active');
        const view = btn.dataset.view;

        try {
            if (view === 'explore') {
                await loadCategory('Beef');
            } else if (view === 'news') {
                showStatus('Loading Pitmaster News...');
                const articles = await api.fetchGrillingNews();
                renderer.renderNews(articles);
                showStatus('');
            } else if (view === 'shop') {
                showStatus('Loading Seasonal Cookbooks...');
                const products = await api.fetchCookbookCatalog();
                renderer.renderProducts(products);
                showStatus('');
            } else if (view === 'planner') {
                showStatus('Weekly Planner view active in sidebar.');
            }
        } catch (err) {
            showStatus(err.message);
        }
    });
});

loadCategory('Beef');
