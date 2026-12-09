# apply-step2.ps1 - NewsFeed with topic filters and saved articles (run from the smokehouse-pantry folder)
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

# 1. js/NewsFeed.mjs
$news = @'
// Topic name -> Guardian search query
const TOPICS = {
  all: { label: 'All BBQ', query: 'barbecue OR grilling' },
  grilling: { label: 'Grilling', query: 'grilling' },
  smoking: { label: 'Smoking', query: 'smoked OR smoking OR brisket' },
  ribs: { label: 'Ribs & Pork', query: 'ribs OR "pulled pork"' },
  fish: { label: 'Fish', query: '"grilled fish" OR "smoked salmon" OR "barbecue fish"' }
};

// Builds an element safely (textContent, no innerHTML)
function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

// Guardian trailText contains HTML tags, so strip them first
function stripTags(value = '') {
  return String(value).replace(/<[^>]*>/g, '');
}

export default class NewsFeed {
  constructor(api, storage, grid, showStatus) {
    this.api = api;
    this.storage = storage;
    this.grid = grid;
    this.showStatus = showStatus;
    this.toolbar = document.getElementById('news-toolbar');
    this.topic = 'all';
    this.savedMode = false;
    this.active = false;       // true while the News tab is showing
    this.cache = new Map();    // topic -> normalized articles (saves API calls)
    this.buildToolbar();
  }

  // Convert a Guardian result into the small object we store and render
  normalize(a) {
    return {
      id: a.id,
      title: a.webTitle,
      url: a.webUrl,
      thumb: a.fields?.thumbnail || '',
      summary: stripTags(a.fields?.trailText) || 'Read the latest outdoor cooking and grilling guide.'
    };
  }

  buildToolbar() {
    this.toolbar.replaceChildren();
    Object.entries(TOPICS).forEach(([key, topic]) => {
      const btn = el('button', 'news-pill', topic.label);
      btn.type = 'button';
      btn.dataset.topic = key;
      btn.addEventListener('click', () => {
        this.topic = key;
        this.savedMode = false;
        this.show();
      });
      this.toolbar.append(btn);
    });

    this.savedBtn = el('button', 'news-pill saved-toggle', '');
    this.savedBtn.type = 'button';
    this.savedBtn.addEventListener('click', () => {
      this.savedMode = !this.savedMode;
      this.show();
    });
    this.toolbar.append(this.savedBtn);
    this.updateToolbar();
  }

  updateToolbar() {
    this.toolbar.querySelectorAll('[data-topic]').forEach((btn) => {
      btn.classList.toggle('active', !this.savedMode && btn.dataset.topic === this.topic);
    });
    this.savedBtn.textContent = `Saved (${this.storage.getReadingList().length})`;
    this.savedBtn.classList.toggle('active', this.savedMode);
  }

  setActive(active) {
    this.active = active;
    this.toolbar.hidden = !active;
  }

  async show() {
    this.setActive(true);
    this.updateToolbar();
    if (this.savedMode) {
      this.showStatus('');
      this.renderArticles(this.storage.getReadingList());
      return;
    }

    const topic = this.topic;
    try {
      let articles = this.cache.get(topic);
      if (!articles) {
        this.showStatus('Loading Pitmaster News...');
        const raw = await this.api.fetchGrillingNews(TOPICS[topic].query);
        articles = raw.map((a) => this.normalize(a));
        this.cache.set(topic, articles);
      }
      // ignore late results if the user already switched topic or tab
      if (!this.active || this.savedMode || topic !== this.topic) return;
      this.showStatus('');
      this.renderArticles(articles);
    } catch (err) {
      if (this.active) this.showStatus(err.message);
    }
  }

  renderArticles(articles) {
    this.grid.replaceChildren();
    if (!articles.length) {
      const msg = this.savedMode
        ? 'No saved articles yet. Use "Save for later" on any article.'
        : 'No grilling articles available right now.';
      this.grid.append(el('p', 'muted', msg));
      return;
    }
    articles.forEach((article) => this.grid.append(this.buildCard(article)));
  }

  buildCard(article) {
    const card = el('article', 'card');
    const img = el('img', 'card-img');
    img.src = article.thumb || 'images/placeholder.svg'; // local fallback image
    img.alt = article.title;
    img.loading = 'lazy';

    const body = el('div', 'card-body');
    body.append(el('span', 'badge', 'Pitmaster News'));
    body.append(el('h3', 'card-title', article.title));
    body.append(el('p', 'muted', article.summary));

    const actions = el('div', 'card-actions');
    const read = el('a', 'btn-secondary', 'Read Article');
    if (/^https:\/\//.test(article.url)) read.href = article.url; // only allow https links
    read.target = '_blank';
    read.rel = 'noopener';

    const saveBtn = el('button', 'btn-primary', '');
    const isSaved = () => this.storage.getReadingList().some((a) => a.id === article.id);
    const label = () => {
      saveBtn.textContent = isSaved() ? '\u2713 Saved' : 'Save for later';
    };
    label();
    saveBtn.addEventListener('click', () => {
      this.storage.toggleSavedArticle(article);
      this.updateToolbar();
      if (this.savedMode) this.renderArticles(this.storage.getReadingList()); // removed card disappears
      else label();
    });

    actions.append(read, saveBtn);
    body.append(actions);
    card.append(img, body);
    return card;
  }
}
'@
[IO.File]::WriteAllText("$PWD\js\NewsFeed.mjs", $news, $utf8)

# 2. ExternalServices: fetchGrillingNews accepts a search query
$es = [IO.File]::ReadAllText("$PWD\js\ExternalServices.mjs")
if (-not $es.Contains("fetchGrillingNews(query")) {
  Patch "js\ExternalServices.mjs" "async fetchGrillingNews() {" "async fetchGrillingNews(query = 'barbecue OR grilling') {"
  Patch "js\ExternalServices.mjs" "q: 'barbecue OR grilling'," "q: query,"
}

# 3. StorageManager: reading list methods
$sm = [IO.File]::ReadAllText("$PWD\js\StorageManager.mjs")
if (-not $sm.Contains("getReadingList")) {
  $methods = @'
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

'@
  Patch "js\StorageManager.mjs" "  // ---- Cart ----" ($methods + "  // ---- Cart ----")
}

# 4. index.html: news toolbar above the status banner
$html = [IO.File]::ReadAllText("$PWD\index.html")
if (-not $html.Contains('id="news-toolbar"')) {
  Patch "index.html" '<div id="status-banner"' ('<div id="news-toolbar" class="news-toolbar" hidden></div>' + "`n      " + '<div id="status-banner"')
}

# 5. main.mjs: import, create NewsFeed, tab switching, news branch
$main = [IO.File]::ReadAllText("$PWD\js\main.mjs")
if (-not $main.Contains("NewsFeed")) {
  Patch "js\main.mjs" "import StoreController from './StoreController.mjs';" "import StoreController from './StoreController.mjs';`nimport NewsFeed from './NewsFeed.mjs';"
  Patch "js\main.mjs" "const store = new StoreController(api, storage);" "const store = new StoreController(api, storage);`nconst newsFeed = new NewsFeed(api, storage, grid, showStatus);"
  Patch "js\main.mjs" "const view = btn.dataset.view;" "const view = btn.dataset.view;`n    newsFeed.setActive(view === 'news');   // show the topic bar only on the News tab`n    document.querySelector('.controls-bar').hidden = view === 'news' || view === 'shop';"

  $pattern = @'
showStatus\('Loading Pitmaster News\.\.\.'\);\s*const articles = await api\.fetchGrillingNews\(\);\s*renderer\.renderNews\(articles\);\s*showStatus\(''\);
'@
  $main = [IO.File]::ReadAllText("$PWD\js\main.mjs")
  $updated = [regex]::Replace($main, $pattern, 'await newsFeed.show();')
  if ($updated -ne $main) {
    [IO.File]::WriteAllText("$PWD\js\main.mjs", $updated, $utf8)
    Write-Host "patched  js\main.mjs (news branch)"
  } else {
    Write-Host "NOT FOUND in js\main.mjs : news branch" -ForegroundColor Yellow
  }
}

# 6. styles.css
$css = [IO.File]::ReadAllText("$PWD\css\styles.css")
if (-not $css.Contains('news-toolbar')) {
  $add = @'

/* News feed */
[hidden] { display: none !important; }
.news-toolbar { display: flex; flex-wrap: wrap; gap: 0.5rem; margin-bottom: 1rem; }
.news-pill {
  background: transparent; color: var(--text-primary);
  border: 1px solid var(--border-subtle); padding: 0.45rem 0.9rem;
  border-radius: 6px; cursor: pointer; font-family: var(--font-body); font-weight: 500;
}
.news-pill.active, .news-pill:hover { background-color: var(--accent-ember); border-color: var(--accent-ember); color: #fff; }
.news-pill.saved-toggle { margin-left: auto; border-color: var(--accent-gold); color: var(--accent-gold); }
.news-pill.saved-toggle.active, .news-pill.saved-toggle:hover { color: #fff; }
.card-actions a.btn-secondary { text-align: center; text-decoration: none; }
'@
  [IO.File]::WriteAllText("$PWD\css\styles.css", $css + $add, $utf8)
  Write-Host "patched  css\styles.css"
}

# 7. Commit and push
git add .
git commit -m "Add NewsFeed with topic filters and saved articles"
git push
