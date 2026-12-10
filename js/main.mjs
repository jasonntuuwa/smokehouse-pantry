import ExternalServices from './ExternalServices.mjs';
import RecipeRenderer from './RecipeRenderer.mjs';
import StorageManager from './StorageManager.mjs';
import RecipeModal from './RecipeModal.mjs';
import PlannerController from './PlannerController.mjs';
import GrillTimer from './GrillTimer.mjs';
import StoreController from './StoreController.mjs';
import NewsFeed from './NewsFeed.mjs';
import { showToast } from './Toast.mjs';


const api = new ExternalServices('7d156fc4-ecdd-49c6-aaa6-f4f3945c38c0'); // paste your Guardian key here
const grid = document.getElementById('content-grid');
const template = document.getElementById('recipe-card-template');
const statusBanner = document.getElementById('status-banner');
const renderer = new RecipeRenderer(grid, template);

function showStatus(message) {
    statusBanner.textContent = message;
    statusBanner.hidden = !message;
}

async function loadBbqStyle(style = 'all') {
    try {
        showStatus('Loading BBQ recipes...');
        const meals = await api.fetchBbqMeals(style);
        renderer.renderRecipes(meals.slice(0, 12), 'Smokehouse BBQ'); // fallback badge label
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
        loadBbqStyle(pill.dataset.bbq); // reads data-bbq from the button
    });
});

document.querySelectorAll('.nav-btn').forEach((btn) => {
    btn.addEventListener('click', async () => {
        document.querySelectorAll('.nav-btn').forEach((b) => b.classList.remove('active'));
        btn.classList.add('active');
        const view = btn.dataset.view;
    // keep the top nav and the mobile bottom nav highlighted together
    document.querySelectorAll(`.nav-btn[data-view="${view}"]`).forEach((b) => b.classList.add('active'));
    newsFeed.setActive(view === 'news');
    store.setShopActive(view === 'shop');   // show the topic bar only on the News tab
    document.querySelector('.controls-bar').hidden = view === 'news' || view === 'shop';

        try {
            if (view === 'explore') {
                await loadBbqStyle('all');
            } else if (view === 'news') {
                await newsFeed.show();
            } else if (view === 'shop') {
                await store.showShop(renderer);
            } else if (view === 'planner') {
                showStatus('');
        document.querySelector('.sidebar').scrollIntoView({ behavior: 'smooth' }); // jump to planner and shopping list
            }
        } catch (err) {
            showStatus(err.message);
        }
    });
});

loadBbqStyle('all'); // initial page load


const storage = new StorageManager();
const recipeModal = new RecipeModal(api, storage);
const planner = new PlannerController(api, storage);
const timer = new GrillTimer();
const store = new StoreController(api, storage);
const newsFeed = new NewsFeed(api, storage, grid, showStatus);

// One listener on the grid handles every "View Recipe" button (event delegation)
grid.addEventListener('click', (e) => {
  const btn = e.target.closest('.view-recipe-btn');
  if (btn) recipeModal.open(btn.dataset.id);
});

// "+ Plan" buttons open the day picker (same delegation pattern as View Recipe)
grid.addEventListener('click', (e) => {
  const btn = e.target.closest('.add-plan-btn');
  if (btn) planner.openPicker({ id: btn.dataset.id, title: btn.dataset.title });
});

// "Add to Cart" buttons on the Shop view (same delegation pattern)
grid.addEventListener('click', (e) => {
  const btn = e.target.closest('.add-cart-btn');
  if (!btn) return;
  store.add(btn.dataset.id);
  showToast(`Added "${btn.closest('.card').querySelector('.card-title').textContent}" to cart`);
  btn.textContent = 'Added \u2713';
  setTimeout(() => { btn.textContent = 'Add to Cart'; }, 1200);
});