const KEYS = {
    favorites: 'smokehouse_favorites',       // array of meal ids
    mealPlan: 'smokehouse_meal_plan',        // { Mon: {id, title}, ... }
    shoppingList: 'smokehouse_shopping_list',// array of ingredient strings
    notes: 'smokehouse_notes',               // { [mealId]: {temp, rub, text} }
    cart: 'smokehouse_cart'                  // array of {id, qty}
};

export default class StorageManager {
    // Safe read: returns fallback if key is missing or JSON is corrupted
    read(key, fallback) {
        try {
            const raw = localStorage.getItem(key);
            return raw ? JSON.parse(raw) : fallback;
        } catch {
            return fallback;
        }
    }
 
    // Safe write: catches errors (storage full, private mode)
    write(key, value) {
        try {
            localStorage.setItem(key, JSON.stringify(value));
            return true;
        } catch {
            return false;
        }
    }

    // ---- Favorites ----
    getFavorites() {
        return this.read(KEYS.favorites, []);
    }

    toggleFavorite(id) {
        const favs = this.getFavorites();
        const updated = favs.includes(id) ? favs.filter((f) => f !== id) : [...favs, id];
        this.write(KEYS.favorites, updated);
        return updated;
    }

    // ---- Meal plan ----
    getMealPlan() {
        return this.read(KEYS.mealPlan, {});
    }

    setMealForDay(day, meal) { // meal = { id, title }
        const plan = this.getMealPlan();
        plan[day] = meal;
        this.write(KEYS.mealPlan, plan);
        return plan;
    }

    clearDay(day) {
        const plan = this.getMealPlan();
        delete plan[day];
        this.write(KEYS.mealPlan, plan);
        return plan;
    }

    // ---- Shopping list ----
    getShoppingList() {
        return this.read(KEYS.shoppingList, []);
    }

    saveShoppingList(items) {
        return this.write(KEYS.shoppingList, items);
    }

    // ---- Notes (per recipe) ----
    getNotes(mealId) {
        const all = this.read(KEYS.notes, {});
        return all[mealId] || { temp: '', rub: '', text: '' };
    }

    saveNotes(mealId, notes) {
        const all = this.read(KEYS.notes, {});
        all[mealId] = notes;
        return this.write(KEYS.notes, all);
    }

    // ---- Reading list (saved news articles) ----
  getReadingList() {
    return this.read('smokehouse_reading_list', []);
  }

  toggleSavedArticle(article) { // article = { id, title, url, thumb, summary }
    const list = this.getReadingList();
    const exists = list.some((a) => a.id === article.id);
    const updated = exists ? list.filter((a) => a.id !== article.id) : [...list, article];
    this.write('smokehouse_reading_list', updated);
    return !exists; // true when the article is now saved
  }
  // ---- Cart ----
    getCart() {
        return this.read(KEYS.cart, []);
    }

    addToCart(id) {
        const cart = this.getCart();
        const existing = cart.find((item) => item.id === id);
        if (existing) existing.qty += 1; // already in cart: bump quantity
        else cart.push({ id, qty: 1 });
        this.write(KEYS.cart, cart);
        return cart;
    }

    removeFromCart(id) {
        const cart = this.getCart().filter((item) => item.id !== id);
        this.write(KEYS.cart, cart);
        return cart;
    }

    clearCart() {
        this.write(KEYS.cart, []);
        return [];
    }
}