/*!
 * RM Kluswerk — main.js
 * Klusbedrijf Rotterdam | kluskunst.nl
 */
(function () {
  'use strict';

  /* =============================================
     HAMBURGER / MOBIEL MENU
     ============================================= */
  const hamburger = document.querySelector('.hamburger');
  const mobileNav = document.querySelector('.mobile-nav');

  if (hamburger && mobileNav) {
    hamburger.addEventListener('click', function () {
      const isOpen = mobileNav.classList.toggle('is-open');
      hamburger.setAttribute('aria-expanded', String(isOpen));
      document.body.style.overflow = isOpen ? 'hidden' : '';
    });

    // Sluit menu bij klik op een link
    mobileNav.querySelectorAll('a').forEach(function (link) {
      link.addEventListener('click', function () {
        mobileNav.classList.remove('is-open');
        hamburger.setAttribute('aria-expanded', 'false');
        document.body.style.overflow = '';
      });
    });

    // Sluit menu bij Escape-toets
    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape' && mobileNav.classList.contains('is-open')) {
        mobileNav.classList.remove('is-open');
        hamburger.setAttribute('aria-expanded', 'false');
        document.body.style.overflow = '';
        hamburger.focus();
      }
    });
  }

  /* =============================================
     STICKY HEADER
     ============================================= */
  var header = document.querySelector('.site-header');
  if (header) {
    window.addEventListener('scroll', function () {
      header.classList.toggle('scrolled', window.scrollY > 40);
    }, { passive: true });
  }

  /* =============================================
     SCROLL-REVEAL (IntersectionObserver)
     ============================================= */
  if ('IntersectionObserver' in window) {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting) {
          entry.target.classList.add('visible');
          io.unobserve(entry.target);
        }
      });
    }, { threshold: 0.1, rootMargin: '0px 0px -40px 0px' });

    document.querySelectorAll('.reveal').forEach(function (el) {
      io.observe(el);
    });
  } else {
    // Fallback: alles direct zichtbaar
    document.querySelectorAll('.reveal').forEach(function (el) {
      el.classList.add('visible');
    });
  }

  /* =============================================
     ACTIEF NAVIGATIE-ITEM
     ============================================= */
  var path = window.location.pathname
    .replace(/\/index\.html$/, '/')
    .replace(/([^/])$/, '$1/');

  document.querySelectorAll('.site-nav a, .mobile-nav a').forEach(function (link) {
    var href = link.getAttribute('href')
      .replace(/\/index\.html$/, '/')
      .replace(/([^/])$/, '$1/');
    if (href === path) {
      link.setAttribute('aria-current', 'page');
    }
  });

  /* =============================================
     CONTACTFORMULIER — statische site (geen PHP)
     Stuurt gebruiker naar WhatsApp met ingevulde naam
     ============================================= */
  document.querySelectorAll('.js-contact-form').forEach(function (form) {
    form.addEventListener('submit', function (e) {
      e.preventDefault();

      var naamEl  = form.querySelector('[name="naam"]');
      var dienstEl = form.querySelector('[name="dienst"]');
      var berichtEl = form.querySelector('[name="bericht"]');

      var naam   = naamEl    ? naamEl.value.trim()    : '';
      var dienst = dienstEl  ? dienstEl.value.trim()  : '';
      var bericht = berichtEl ? berichtEl.value.trim() : '';

      var tekst = 'Hallo René,';
      if (naam)    tekst += ' ik ben ' + naam + '.';
      if (dienst)  tekst += ' Ik heb interesse in: ' + dienst + '.';
      if (bericht) tekst += ' ' + bericht;
      if (!naam && !dienst && !bericht) tekst += ' Ik heb een vraag over een klus.';

      var url = 'https://wa.me/31628840490?text=' + encodeURIComponent(tekst);
      window.open(url, '_blank', 'noopener,noreferrer');
    });
  });

  /* =============================================
     SMOOTH SCROLL voor ankerlinks
     ============================================= */
  document.querySelectorAll('a[href^="#"]').forEach(function (anchor) {
    anchor.addEventListener('click', function (e) {
      var target = document.querySelector(this.getAttribute('href'));
      if (target) {
        e.preventDefault();
        target.scrollIntoView({ behavior: 'smooth', block: 'start' });
      }
    });
  });

})();
