// Hides the story's top bar while the reader scrolls down, draws the reading
// line, and repeats the back and sources links at the end of the story.
(() => {
  const root = document.documentElement;
  const line = document.createElement('div');
  line.className = 'story-progress';
  line.setAttribute('aria-hidden', 'true');

  let last = window.scrollY;
  const update = () => {
    const y = window.scrollY;
    const max = root.scrollHeight - window.innerHeight;
    line.style.transform = `scaleX(${max > 0 ? Math.min(1, Math.max(0, y / max)) : 0})`;
    // Ignore jitters of a few pixels so the bar doesn't flicker.
    if (y < 80) delete root.dataset.bar;
    else if (y > last + 4) root.dataset.bar = 'hidden';
    else if (y < last - 4) delete root.dataset.bar;
    else return;
    last = y;
  };

  const addExtras = () => {
    const bar = document.querySelector('body > .bdd-back, body > .site-nav');
    if (!bar) return;
    const end = document.createElement('nav');
    end.className = 'story-end';
    end.setAttribute('aria-label', 'End of story');
    // The bar's back link and its sources link; in-page links are left out.
    for (const a of bar.querySelectorAll('a:not([href^="#"])')) end.append(a.cloneNode(true));
    document.body.append(line, end);
    addEventListener('scroll', update, { passive: true });
    addEventListener('resize', update);
    update();
  };

  // Wait for load so server-rendered stories have finished hydrating.
  if (document.readyState === 'complete') addExtras();
  else addEventListener('load', addExtras);
})();
