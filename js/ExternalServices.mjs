const MEALDB_BASE = 'https://www.themealdb.com/api/json/v1/1';
const OFF_BASE = 'https://world.openfoodfacts.org/cgi/search.pl';
const GUARDIAN_BASE = 'https://content.guardianapis.com/search';

export default class ExternalServices {
    constructor(guardianApiKey = 'test') {
        this.guardianApiKey = guardianApiKey;
    }

    async searchMealsByName(query) {
        const url = `${MEALDB_BASE}/search.php?s=${encodeURIComponent(query)}`;
        const response = await fetch(url);
        if (!response.ok) throw new Error('Failed to fetch recipes from TheMealDB');
        const data = await response.json();
        return data.meals || [];
    }

    // BBQ style -> targeted keywords, fetched in parallel, deduplicated by idMeal
    async fetchBbqMeals(style = 'all') {
        const keywordMap = {
            all: ['bbq', 'grill', 'ribs', 'burger', 'smoked', 'salmon'],
            ribs: ['ribs', 'pulled pork', 'bbq pork'],
            burger: ['burger'],
            grill: ['grill', 'smoked', 'skewers', 'kebab'],
            steak: ['steak', 'brisket', 'roast beef'],
            fish: ['smoked haddock', 'salmon', 'grilled fish', 'mackerel', 'trout']
        };

        const keywords = keywordMap[style] || keywordMap.all; // unknown style falls back to all
        const results = await Promise.all(keywords.map((word) => this.searchMealsByName(word)));

        const uniqueMeals = new Map(); // Map keyed by idMeal removes duplicates
        results.flat().forEach((meal) => {
            if (meal && !uniqueMeals.has(meal.idMeal)) {
                uniqueMeals.set(meal.idMeal, meal);
            }
        });
        return Array.from(uniqueMeals.values());
    }

    async filterMealsByCategory(category) {
        const url = `${MEALDB_BASE}/filter.php?c=${encodeURIComponent(category)}`;
        const response = await fetch(url);
        if (!response.ok) throw new Error('Failed to filter recipes by category');
        const data = await response.json();
        return data.meals || [];
    }

    async getMealById(id) {
        const url = `${MEALDB_BASE}/lookup.php?i=${encodeURIComponent(id)}`;
        const response = await fetch(url);
        if (!response.ok) throw new Error('Failed to load recipe details');
        const data = await response.json();
        return data.meals ? data.meals[0] : null;
    }

    async searchIngredientNutrition(ingredientName) {
        const params = new URLSearchParams({
            search_terms: ingredientName,
            search_simple: '1',
            action: 'process',
            json: '1',
            page_size: '5',
            fields: 'product_name,nutriscore_grade,allergens_tags,nutriments'
        });
        const response = await fetch(`${OFF_BASE}?${params.toString()}`);
        if (!response.ok) throw new Error('Failed to fetch Open Food Facts data');
        const data = await response.json();
        return data.products || [];
    }

    async fetchGrillingNews(query = 'barbecue OR grilling') {
        const params = new URLSearchParams({
            q: query,
      section: 'food',   // Guardian Food section only
            'show-fields': 'thumbnail,trailText',
            'page-size': '30',
            'api-key': this.guardianApiKey
        });
        const response = await fetch(`${GUARDIAN_BASE}?${params.toString()}`);
        if (!response.ok) throw new Error('Failed to load Pitmaster News');
        const data = await response.json();
        return data.response?.results || [];
    }

    async fetchCookbookCatalog() {
        const response = await fetch('./data/products.json');
        if (!response.ok) throw new Error('Failed to load cookbook catalog');
        return response.json();
    }
}