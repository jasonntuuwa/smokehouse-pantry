# apply-step3.ps1 - Shop format filters + checkout validation (run from the smokehouse-pantry folder)
$utf8 = New-Object System.Text.UTF8Encoding($false)

# Helper: replace one exact string in a file, and say whether it worked
function Patch($file, $old, $new) {
  $p = "$PWD\$file"
  $t = [IO.File]::ReadAllText($p)
  if ($t.Contains($old)) {
    [IO.File]::WriteAllText($p, $t.Replace($old, $new), $utf8)
    Write-Host "patched  $file"
  } else {
    Write-Host "NOT FOUND in $file : $old" -ForegroundColor Yellow
  }
}

# 1. js/StoreController.mjs (full replacement)
$store = @'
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
    this.catalogError = '';
    this.format = 'all';        // current Shop format filter
    this.renderer = null;       // set by showShop()
    this.shopActive = false;

    this.drawer = document.getElementById('cart-drawer');
    this.overlay = document.getElementById('cart-overlay');
    this.itemsList = document.getElementById('cart-items');
    this.totalEl = document.getElementById('cart-total');
    this.countEl = document.getElementById('cart-count');
    this.messageEl = document.getElementById('cart-message');
    this.checkoutBtn = document.getElementById('checkout-btn');
    this.shopToolbar = document.getElementById('shop-toolbar');

    // checkout form fields
    this.form = document.getElementById('checkout-form');
    this.fields = {
      name: document.getElementById('checkout-name'),
      email: document.getElementById('checkout-email'),
      address: document.getElementById('checkout-address')
    };
    this.errorEls = {
      name: document.getElementById('checkout-name-error'),
      email: document.getElementById('checkout-email-error'),
      address: document.getElementById('checkout-address-error')
    };
    this.addressField = document.getElementById('checkout-address-field');

    document.getElementById('cart-toggle-btn').addEventListener('click', () => this.open());
    document.getElementById('cart-close-btn').addEventListener('click', () => this.close());
    this.overlay.addEventListener('click', () => this.close());
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') this.close();
    });

    // submit runs validation, then the simulated checkout
    this.form.addEventListener('submit', (e) => {
      e.preventDefault();
      this.checkout();
    });
    // clear a field's error as soon as the user edits it
    Object.keys(this.fields).forEach((key) => {
      this.fields[key].addEventListener('input', () => this.showError(key, ''));
    });

    // one listener handles every + and remove button in the cart
    this.itemsList.addEventListener('click', (e) => {
      const plus = e.target.closest('.qty-up');
      const remove = e.target.closest('.remove-item');
      if (plus) this.storage.addToCart(plus.dataset.id);
      if (remove) this.storage.removeFromCart(remove.dataset.id);
      if (plus || remove) this.render();
    });

    this.render(); // shows the saved cart count right away
    this.catalogReady = this.loadCatalog();
  }

  async loadCatalog() {
    try {
      this.catalog = await this.api.fetchCookbookCatalog();
    } catch (err) {
      this.catalogError = err.message;
      this.messageEl.textContent = err.message;
    }
    this.render();
  }

  // ---- Shop view: format filters ----
  setShopActive(active) {
    this.shopActive = active;
    this.shopToolbar.hidden = !active;
  }

  async showShop(renderer) {
    this.renderer = renderer;
    await this.catalogReady;
    if (!this.catalog.length) throw new Error(this.catalogError || 'Failed to load cookbook catalog');
    this.setShopActive(true);
    this.buildShopToolbar();
    this.renderShop();
  }

  buildShopToolbar() {
    this.shopToolbar.replaceChildren();
    const formats = ['all', ...new Set(this.catalog.map((p) => p.format))];
    formats.forEach((format) => {
      const btn = el('button', 'news-pill', format === 'all' ? 'All Formats' : format);
      btn.type = 'button';
      btn.classList.toggle('active', format === this.format);
      btn.addEventListener('click', () => {
        this.format = format;
        this.buildShopToolbar();
        this.renderShop();
      });
      this.shopToolbar.append(btn);
    });
  }

  renderShop() {
    const products = this.format === 'all'
      ? this.catalog
      : this.catalog.filter((p) => p.format === this.format);
    this.renderer.renderProducts(products);
  }

  // ---- Cart drawer ----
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

  // True when the cart holds a physical (Hardcover) book, so an address is needed
  needsShipping() {
    return this.storage.getCart().some((entry) => {
      const product = this.catalog.find((p) => p.id === entry.id);
      return product && product.format === 'Hardcover';
    });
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
    this.addressField.hidden = !this.needsShipping(); // address only for hardcover orders
  }

  // ---- Checkout validation ----
  showError(key, message) {
    this.errorEls[key].textContent = message;
    this.fields[key].setAttribute('aria-invalid', message ? 'true' : 'false');
  }

  validate() {
    const errors = {};
    const name = this.fields.name.value.trim();
    const email = this.fields.email.value.trim();
    const address = this.fields.address.value.trim();

    if (name.length < 2) errors.name = 'Please enter your full name.';
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email)) errors.email = 'Please enter a valid email address.';
    if (this.needsShipping() && address.length < 8) {
      errors.address = 'Please enter a shipping address for hardcover books.';
    }
    return errors;
  }

  // Simulated checkout: validates the form, then shows an order confirmation (no payment)
  checkout() {
    if (!this.storage.getCart().length) return;

    const errors = this.validate();
    ['name', 'email', 'address'].forEach((key) => this.showError(key, errors[key] || ''));
    const firstBad = ['name', 'email', 'address'].find((key) => errors[key]);
    if (firstBad) {
      this.fields[firstBad].focus(); // move keyboard focus to the first problem
      this.messageEl.textContent = 'Please fix the highlighted fields.';
      return;
    }

    const email = this.fields.email.value.trim();
    const orderNumber = `SP-${Date.now().toString().slice(-6)}`;
    this.storage.clearCart();
    this.form.reset();
    this.render();
    this.messageEl.textContent = `Order ${orderNumber} placed! A confirmation would be sent to ${email}. (Simulated checkout, no payment taken.)`;
  }
}
'@
[IO.File]::WriteAllText("$PWD\js\StoreController.mjs", $store, $utf8)

# 2. index.html: shop toolbar and checkout form
$html = [IO.File]::ReadAllText("$PWD\index.html")
if (-not $html.Contains('id="shop-toolbar"')) {
  Patch "index.html" '<div id="news-toolbar"' ('<div id="shop-toolbar" class="news-toolbar" hidden></div>' + "`n      " + '<div id="news-toolbar"')
}
if (-not $html.Contains('id="checkout-form"')) {
  $form = @'
<form id="checkout-form" class="checkout-form" novalidate>
        <div class="field">
          <label for="checkout-name">Full name</label>
          <input id="checkout-name" type="text" autocomplete="name" maxlength="80">
          <span id="checkout-name-error" class="field-error" role="alert"></span>
        </div>
        <div class="field">
          <label for="checkout-email">Email</label>
          <input id="checkout-email" type="email" autocomplete="email" maxlength="120">
          <span id="checkout-email-error" class="field-error" role="alert"></span>
        </div>
        <div class="field" id="checkout-address-field" hidden>
          <label for="checkout-address">Shipping address (hardcover orders)</label>
          <input id="checkout-address" type="text" autocomplete="street-address" maxlength="160">
          <span id="checkout-address-error" class="field-error" role="alert"></span>
        </div>
        <button type="submit" id="checkout-btn" class="btn-primary" disabled>Place order</button>
      </form>
'@
  $form = $form.TrimEnd()
  Patch "index.html" '<button type="button" id="checkout-btn" class="btn-primary" disabled>Checkout</button>' $form
}

# 3. main.mjs: Shop tab uses the new StoreController.showShop
$main = [IO.File]::ReadAllText("$PWD\js\main.mjs")
if (-not $main.Contains("store.showShop")) {
  Patch "js\main.mjs" "newsFeed.setActive(view === 'news');" "newsFeed.setActive(view === 'news');`n    store.setShopActive(view === 'shop');"

  $pattern = @'
showStatus\('Loading Seasonal Cookbooks\.\.\.'\);\s*const products = await api\.fetchCookbookCatalog\(\);\s*renderer\.renderProducts\(products\);\s*showStatus\(''\);
'@
  $main = [IO.File]::ReadAllText("$PWD\js\main.mjs")
  $updated = [regex]::Replace($main, $pattern, 'await store.showShop(renderer);')
  if ($updated -ne $main) {
    [IO.File]::WriteAllText("$PWD\js\main.mjs", $updated, $utf8)
    Write-Host "patched  js\main.mjs (shop branch)"
  } else {
    Write-Host "NOT FOUND in js\main.mjs : shop branch" -ForegroundColor Yellow
  }
}

# 4. styles.css
$css = [IO.File]::ReadAllText("$PWD\css\styles.css")
if (-not $css.Contains('field-error')) {
  $add = @'

/* Checkout form */
.checkout-form { margin: 0.5rem 0; }
.checkout-form .field { margin-bottom: 0.6rem; }
.field-error { display: block; min-height: 1.1rem; color: #ff8a6b; font-size: 0.8rem; }
.field input[aria-invalid="true"] { border-color: var(--accent-ember); }
.checkout-form .btn-primary { width: 100%; }
.cart-footer { max-height: 60vh; overflow-y: auto; }
'@
  [IO.File]::WriteAllText("$PWD\css\styles.css", $css + $add, $utf8)
  Write-Host "patched  css\styles.css"
}

# 5. Commit and push
git add .
git commit -m "Add Shop format filters and checkout validation"
git push
