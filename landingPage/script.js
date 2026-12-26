const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;

if (!calm && 'IntersectionObserver' in window) {
  // Sections fade in on scroll
  document.documentElement.classList.add('js');
  const io = new IntersectionObserver((entries) => {
    entries.forEach((e) => {
      if (e.isIntersecting) {
        e.target.classList.add('show');
        io.unobserve(e.target);
      }
    });
  }, { threshold: 0.1 });
  document.querySelectorAll('section > div, footer > div').forEach((el) => {
    el.classList.add('reveal');
    io.observe(el);
  });

  // Voice line types itself, then the transaction appears
  const voice = document.getElementById('voice');
  const result = document.getElementById('result');
  const text = voice.textContent;
  let i = 0;
  voice.textContent = '\u00a0';
  result.classList.add('wait');
  const timer = setInterval(() => {
    voice.textContent = text.slice(0, ++i);
    if (i >= text.length) {
      clearInterval(timer);
      result.classList.remove('wait');
    }
  }, 55);
}