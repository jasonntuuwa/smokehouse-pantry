// Builds an element safely (textContent, no innerHTML)
function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

export default class StoreController {
  constructor(api, storage) {
    this.api = api;
    this.storage = storage;
    this.catalog = [];
    this.drawer = document.getElementById('cart-drawer');
    this.overlay = document.getElementById('cart-overlay');
    this.itemsList = document.getElementById('cart-items');
    this.totalEl = document.getElementById('cart-total');
    this.countEl = document.getElementById('cart-count');
    this.messageEl = document.getElementById('cart-message');
    this.checkoutBtn = document.getElementById('checkout-btn');

    document.getElementById('cart-toggle-btn').addEventListener('click', () => this.open());
    document.getElementById('cart-close-btn').addEventListener('click', () => this.close());
    this.overlay.addEventListener('click', () => this.close());
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') this.close();
    });
    this.checkoutBtn.addEventListener('click', () => this.checkout());

    // one listener handles every + and remove button in the cart
    this.itemsList.addEventListener('click', (e) => {
      const plus = e.target.closest('.qty-up');
      const remove = e.target.closest('.remove-item');
      if (plus) this.storage.addToCart(plus.dataset.id);
      if (remove) this.storage.removeFromCart(remove.dataset.id);
      if (plus || remove) this.render();
    });

    this.render(); // shows the saved cart count right away
    this.loadCatalog();
  }

  async loadCatalog() {
    try {
      this.catalog = await this.api.fetchCookbookCatalog();
    } catch (err) {
      this.messageEl.textContent = err.message;
    }
    this.render();
  }

  open() {
    this.drawer.classList.add('open');
    this.drawer.setAttribute('aria-hidden', 'false');
    this.overlay.hidden = false;
  }

  close() {
    this.drawer.classList.remove('open');
    this.drawer.setAttribute('aria-hidden', 'true');
    this.overlay.hidden = true;
  }

  add(id) {
    this.storage.addToCart(id);
    this.messageEl.textContent = '';
    this.render();
  }

  render() {
    const cart = this.storage.getCart();
    let total = 0;
    let count = 0;
    this.itemsList.replaceChildren();

    if (!cart.length) {
      this.itemsList.append(el('li', 'muted', 'Your cart is empty.'));
    }

    cart.forEach((entry) => {
      const product = this.catalog.find((p) => p.id === entry.id);
      count += entry.qty;
      if (product) total += product.price * entry.qty;

      const li = el('li', 'cart-item');
      const info = el('div', 'cart-item-info');
      info.append(el('strong', '', product ? product.title : entry.id));
      info.append(el('span', 'muted', product ? `$${product.price.toFixed(2)} x ${entry.qty}` : `Qty ${entry.qty}`));

      const plus = el('button', 'btn-secondary qty-up', '+');
      plus.dataset.id = entry.id;
      plus.setAttribute('aria-label', 'Add one more');
      const remove = el('button', 'btn-secondary remove-item', 'Remove');
      remove.dataset.id = entry.id;

      li.append(info, plus, remove);
      this.itemsList.append(li);
    });

    this.countEl.textContent = count;
    this.totalEl.textContent = `$${total.toFixed(2)}`;
    this.checkoutBtn.disabled = cart.length === 0;
  }

  // Simulated checkout: no payment, just an order confirmation
  checkout() {
    if (!this.storage.getCart().length) return;
    const orderNumber = `SP-${Date.now().toString().slice(-6)}`;
    this.storage.clearCart();
    this.render();
    this.messageEl.textContent = `Order ${orderNumber} placed! (Simulated checkout, no payment taken.)`;
  }
}