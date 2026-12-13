/// Извлечение текста статьи и блокировка рекламы на странице.
class ArticlePayload {
  ArticlePayload({
    required this.title,
    required this.byline,
    required this.text,
    required this.url,
  });

  final String title;
  final String byline;
  final String text;
  final String url;
}

const String articleScript = r"""
(function () {
  function pick() {
    var nodes = document.querySelectorAll('article, main, [role=main], .post, .entry-content, .article-body, #content');
    var best = null, len = 0;
    for (var i = 0; i < nodes.length; i++) {
      var t = (nodes[i].innerText || '').trim();
      if (t.length > len) { len = t.length; best = nodes[i]; }
    }
    if (!best || len < 300) { best = document.body; }
    return best;
  }
  var body = pick();
  var text = body ? (body.innerText || '') : '';
  text = text.replace(/\n{3,}/g, '\n\n').replace(/[ \t]{2,}/g, ' ').trim();
  var title = (document.title || '').trim();
  var h1 = document.querySelector('h1');
  if (h1 && (h1.innerText || '').trim().length > 5) { title = h1.innerText.trim(); }
  var byline = '';
  var meta = document.querySelector('meta[name=author]');
  if (meta && meta.content) { byline = meta.content; }
  if (!byline) {
    var a = document.querySelector('[rel=author], .author, .byline');
    if (a) { byline = (a.innerText || '').trim(); }
  }
  return JSON.stringify({ title: title, byline: byline, text: text });
})();
""";

const String adBlockScript = r"""
(function () {
  var selectors = [
    'ins.adsbygoogle',
    '[data-ad]',
    '[data-ad-slot]',
    '[id*="google_ads"]',
    '[id*="yandex_rtb"]',
    '[class*="advert"]',
    '[id*="advert"]',
    '[class*="banner-ad"]',
    '[class*="adsbygoogle"]',
    'iframe[src*="ads"]',
    'iframe[src*="/rtb"]',
    '[class*="sponsored"]'
  ];
  var hidden = 0;
  for (var i = 0; i < selectors.length; i++) {
    var list;
    try { list = document.querySelectorAll(selectors[i]); } catch (e) { continue; }
    for (var j = 0; j < list.length; j++) {
      var el = list[j];
      if (el.getAttribute('data-shubka-ad') === '1') { continue; }
      el.setAttribute('data-shubka-ad', '1');
      el.style.setProperty('display', 'none', 'important');
      hidden++;
    }
  }
  return String(hidden);
})();
""";
