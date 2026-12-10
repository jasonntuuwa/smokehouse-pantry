import { showToast } from './Toast.mjs';

// Keeps articles that actually mention barbecue-style cooking
const RELEVANT = /barbecue|barbeque|bbq|grill|smok(e|ed|ing|y)|brisket|ribs|charcoal|skewer|kebab|pitmaster|steak|burger|sausage/i;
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
        const all = raw.map((a) => this.normalize(a));
        const relevant = all.filter((a) => RELEVANT.test(`${a.title} ${a.summary}`));
        articles = (relevant.length >= 3 ? relevant : all).slice(0, 9); // fall back to Food section results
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
      const nowSaved = this.storage.toggleSavedArticle(article);
      showToast(nowSaved ? 'Saved to reading list' : 'Removed from reading list');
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