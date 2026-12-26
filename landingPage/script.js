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

const phoneCarousel = document.querySelector('[data-phone-carousel]');

if (phoneCarousel) {
  const slides = [
    { src: 'screenshots/Dark.png', title: 'Dashboard · dark mode', alt: 'Coinly dashboard in dark mode' },
    { src: 'screenshots/dashboard.png', title: 'Dashboard', alt: 'Coinly dashboard' },
    { src: 'screenshots/Adding option.png', title: 'Add a transaction', alt: 'Add transaction options' },
    { src: 'screenshots/AI.png', title: 'AI assistant', alt: 'Coinly AI assistant chat' },
    { src: 'screenshots/Activity.png', title: 'Activity', alt: 'Transactions activity screen' },
    { src: 'screenshots/budget.png', title: 'Monthly budget', alt: 'Monthly budget screen' },
    { src: 'screenshots/accounts.png', title: 'Accounts', alt: 'Coinly accounts screen' },
    { src: 'screenshots/bankAccounts.png', title: 'Bank accounts', alt: 'Bank accounts screen' },
    { src: 'screenshots/Subscription.png', title: 'Bills and subscriptions', alt: 'Bills and subscriptions screen' },
    { src: 'screenshots/export data.png', title: 'Export data', alt: 'Coinly export data screen' },
    { src: 'screenshots/exportFilePreview.png', title: 'Export preview', alt: 'Export file preview screen' },
    { src: 'screenshots/Profile.png', title: 'Your profile', alt: 'Coinly profile screen' },
  ];
  const image = phoneCarousel.querySelector('#phone-slide');
  const caption = phoneCarousel.querySelector('#phone-caption');
  const counter = phoneCarousel.querySelector('#phone-counter');
  const announcement = phoneCarousel.querySelector('#phone-announcement');
  const previous = phoneCarousel.querySelector('[data-phone-prev]');
  const next = phoneCarousel.querySelector('[data-phone-next]');
  const toggle = phoneCarousel.querySelector('[data-phone-toggle]');
  const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  let current = 0;
  let timer = null;
  let transition = 0;
  let pausedByUser = false;
  let interacting = false;

  const updateTimer = () => {
    if (timer !== null) {
      window.clearInterval(timer);
      timer = null;
    }

    if (!reducedMotion && !pausedByUser && !interacting && !document.hidden) {
      timer = window.setInterval(() => showSlide(current + 1), 4800);
    }
  };

  const showSlide = (index, announce = false) => {
    current = (index + slides.length) % slides.length;
    const slideIndex = current;
    const slide = slides[slideIndex];
    const request = ++transition;
    const preload = new Image();

    preload.onload = () => {
      if (request !== transition) return;
      image.classList.add('is-changing');
      window.setTimeout(() => {
        if (request !== transition) return;
        image.src = slide.src;
        image.alt = slide.alt;
        caption.textContent = slide.title;
        counter.textContent = `${String(slideIndex + 1).padStart(2, '0')} / ${slides.length}`;
        announcement.textContent = announce
          ? `${slide.title}, screen ${slideIndex + 1} of ${slides.length}`
          : '';
        image.classList.remove('is-changing');
      }, 180);
    };
    preload.onerror = () => {
      if (request === transition) {
        image.classList.remove('is-changing');
        console.error(`Unable to load app screenshot: ${slide.src}`);
      }
    };
    preload.src = slide.src;
    updateTimer();
  };

  previous.addEventListener('click', () => showSlide(current - 1, true));
  next.addEventListener('click', () => showSlide(current + 1, true));
  toggle.addEventListener('click', () => {
    pausedByUser = !pausedByUser;
    toggle.textContent = pausedByUser ? 'Play' : 'Pause';
    toggle.setAttribute('aria-label', pausedByUser ? 'Resume slideshow' : 'Pause slideshow');
    toggle.setAttribute('aria-pressed', String(pausedByUser));
    updateTimer();
  });
  phoneCarousel.addEventListener('mouseenter', () => {
    interacting = true;
    updateTimer();
  });
  phoneCarousel.addEventListener('mouseleave', () => {
    interacting = false;
    updateTimer();
  });
  phoneCarousel.addEventListener('focusin', () => {
    interacting = true;
    updateTimer();
  });
  phoneCarousel.addEventListener('focusout', () => {
    window.setTimeout(() => {
      interacting = phoneCarousel.contains(document.activeElement);
      updateTimer();
    }, 0);
  });
  document.addEventListener('visibilitychange', updateTimer);

  toggle.hidden = reducedMotion;
  updateTimer();
}