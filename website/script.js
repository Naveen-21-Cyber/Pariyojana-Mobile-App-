'use strict';

/* ═══════════════════════════════════════════════════════════════════
   PARIYOJANA — Website Script
   Preloader → Cinematic zoom-out → GSAP reveals → Carousel removed
   All interactions, timer demo, BYOK demo, nav, Google Play Pre-Reg, QR Code
═══════════════════════════════════════════════════════════════════ */

/* ── GLOBAL STATE ───────────────────────────────────────────────── */
let timerInterval = null;
let timerRunning = false;
let timerTotal = 25 * 60;
let timerLeft = 25 * 60;
let shlokaIdx = 0;

const SHLOKAS = [
  { s: 'योगः कर्मसु कौशलम्', e: 'Excellence in action is true Yoga. — BG 2.50' },
  { s: 'कर्मण्येवाधिकारस्ते', e: 'You have a right to your duty, not its fruits. — BG 2.47' },
  { s: 'उद्धरेदात्मनात्मानं', e: 'Elevate yourself; do not degrade yourself. — BG 6.5' },
  { s: 'नैनं छिन्दन्ति शस्त्राणि', e: 'The soul is unbreakable. Stay resilient. — BG 2.23' },
  { s: 'सर्वधर्मान्परित्यज्य', e: 'Surrender doubt and step forward without fear. — BG 18.66' },
];

/* ═══════════════════════════════════════════════════════════════════
   ENTRY POINT — Instant App Initialization
═══════════════════════════════════════════════════════════════════ */
let appInitialized = false;

function launchApp() {
  if (appInitialized) return;
  appInitialized = true;
  initApp();
}

if (document.readyState === 'interactive' || document.readyState === 'complete') {
  launchApp();
} else {
  document.addEventListener('DOMContentLoaded', launchApp);
  window.addEventListener('load', launchApp);
}

/* ═══════════════════════════════════════════════════════════════════
   1. APP INITIALIZATION & GSAP SETUP
═══════════════════════════════════════════════════════════════════ */
function initApp() {
  // Trigger cinematic reveal animation on hero text
  const zoomTarget = document.querySelector('.hero-zoom-target');
  if (zoomTarget) {
    setTimeout(() => {
      zoomTarget.classList.add('zoom-animate');
    }, 60);
  }

  // Initialize Apple Cinematic Preloader
  initAppleIntro();

  // Initialize all interactive components
  initLenis();
  initGSAP();
  initNav();
  initGooglePlayPreReg();
  initReleaseChangelog();
  initTimerDemo();
  initNavToggle();
  initGooglePlayDate();
  initAppleCinema();
  initPreRegisterModal();
  initAppleTextScrub();
  init3DCardTilt();
  initHeroScreenTabs();
  init3DHeroDevice();
  initEnclaveSimulator();
  initKeynoteStatCounters();
  initNavScrollProgress();
  initByokStreamingDemo();
  initDevCloneCopy();
  initLaunchCelebration();
  initContactForm();
}

/* ═══════════════════════════════════════════════════════════════════
   3. LENIS SMOOTH SCROLL (Ultra-Smooth 120fps Hardware-Accelerated)
═══════════════════════════════════════════════════════════════════ */
function initLenis() {
  if (typeof Lenis === 'undefined') return;
  const lenis = new Lenis({
    duration: 1.0,
    lerp: 0.1,
    smoothWheel: true,
    wheelMultiplier: 1.0,
    touchMultiplier: 1.0,
    infinite: false,
  });

  window.lenis = lenis;

  // Single unified RAF loop via GSAP ticker
  if (typeof gsap !== 'undefined') {
    gsap.ticker.add((time) => {
      lenis.raf(time * 1000);
    });
    gsap.ticker.lagSmoothing(0);
  } else {
    function raf(time) {
      lenis.raf(time);
      requestAnimationFrame(raf);
    }
    requestAnimationFrame(raf);
  }
}

/* ═══════════════════════════════════════════════════════════════════
   4. GSAP SCROLL REVEALS
═══════════════════════════════════════════════════════════════════ */
function initGSAP() {
  if (typeof gsap === 'undefined' || typeof ScrollTrigger === 'undefined') {
    // Fallback: reveal all elements immediately
    document.querySelectorAll('.reveal-up,.reveal-left,.reveal-right').forEach(el => {
      el.classList.add('revealed');
    });
    return;
  }

  // Mobile viewport safety: reveal all elements immediately to prevent blank sections on touch scroll
  if (window.innerWidth <= 992) {
    document.querySelectorAll('.reveal-up, .reveal-left, .reveal-right').forEach(el => {
      el.classList.add('revealed');
      el.style.opacity = '1';
      el.style.transform = 'none';
    });
    return;
  }

  // Sync GSAP ScrollTrigger with Lenis smooth scroll
  if (window.lenis) {
    window.lenis.on('scroll', ScrollTrigger.update);
  }

  // Scroll-reveal for .reveal-up, .reveal-left, .reveal-right
  const revealEls = document.querySelectorAll('.reveal-up,.reveal-left,.reveal-right');
  revealEls.forEach((el, i) => {
    ScrollTrigger.create({
      trigger: el,
      start: 'top 88%',
      onEnter: () => {
        gsap.to(el, {
          opacity: 1, y: 0, x: 0, scale: 1,
          duration: 0.75,
          delay: (i % 4) * 0.06,
          ease: 'power3.out',
          force3D: true,
          onStart: () => el.classList.add('revealed'),
        });
      },
      once: true,
    });
  });

  // Stagger feat-cards within grid
  document.querySelectorAll('.feat-grid').forEach(grid => {
    const cards = grid.querySelectorAll('.feat-card');
    ScrollTrigger.create({
      trigger: grid,
      start: 'top 85%',
      onEnter: () => {
        gsap.fromTo(cards,
          { opacity: 0, y: 35, scale: 0.97 },
          { opacity: 1, y: 0, scale: 1, duration: 0.68, stagger: 0.06, ease: 'power3.out', force3D: true }
        );
      },
      once: true,
    });
  });

  // Hero elements stagger after zoom animation settles
  setTimeout(() => {
    const heroEls = document.querySelectorAll('.hero-status-pill,.hero-title-sub,.motto-strip,.hero-sub,.hero-actions,.hero-metrics-bar,.hero-offline-notice,.hero-mockup');
    gsap.fromTo(heroEls,
      { opacity: 0, y: 18 },
      { opacity: 1, y: 0, duration: 0.65, stagger: 0.08, ease: 'power3.out', force3D: true }
    );
  }, 450);
}

/* ═══════════════════════════════════════════════════════════════════
   5. NAVIGATION — scroll-shrink + active link
═══════════════════════════════════════════════════════════════════ */
function initNav() {
  const nav = document.getElementById('nav');
  if (!nav) return;

  // Scroll-shrink effect
  window.addEventListener('scroll', () => {
    nav.classList.toggle('scrolled', window.scrollY > 60);
  }, { passive: true });

  // Active nav link highlighting
  const sections = document.querySelectorAll('section[id], div[id]');
  const navLinks = document.querySelectorAll('.nav-links a');

  const obs = new IntersectionObserver((entries) => {
    entries.forEach(e => {
      if (e.isIntersecting) {
        const id = e.target.id;
        navLinks.forEach(a => {
          const href = a.getAttribute('href');
          a.style.color = href === `#${id}` ? 'var(--coral)' : '';
          a.style.background = href === `#${id}` ? 'rgba(255,82,43,0.15)' : '';
        });
      }
    });
  }, { threshold: 0.35 });

  sections.forEach(s => obs.observe(s));
}

/* ── Mobile nav toggle ─────────────────────────────────────────── */
function initNavToggle() {
  const toggle = document.getElementById('navToggle');
  const links = document.getElementById('navLinks');
  if (!toggle || !links) return;

  toggle.addEventListener('click', () => {
    const open = links.classList.toggle('open');
    toggle.setAttribute('aria-expanded', open);
    // Animate hamburger → X
    const spans = toggle.querySelectorAll('span');
    if (open) {
      spans[0].style.transform = 'rotate(45deg) translate(5px,5px)';
      spans[1].style.opacity = '0';
      spans[2].style.transform = 'rotate(-45deg) translate(5px,-5px)';
    } else {
      spans.forEach(s => { s.style.transform = ''; s.style.opacity = ''; });
    }
  });

  // Close on link click
  links.querySelectorAll('a').forEach(a => {
    a.addEventListener('click', () => {
      links.classList.remove('open');
      toggle.setAttribute('aria-expanded', 'false');
      toggle.querySelectorAll('span').forEach(s => { s.style.transform = ''; s.style.opacity = ''; });
    });
  });

  // Close on outside click
  document.addEventListener('click', (e) => {
    if (!toggle.contains(e.target) && !links.contains(e.target)) {
      links.classList.remove('open');
    }
  });
}

/* ═══════════════════════════════════════════════════════════════════
   6. GOOGLE PLAY STORE PRE-REGISTRATION & RELEASE CHANGELOG
   - Official Store URL: https://play.google.com/store/apps/details?id=com.navii.pariyojana
   - Launch Date: 10 October 2026 00:00:00 IST
   - Support Email: PariyojanaOfficial2026@gmail.com
═══════════════════════════════════════════════════════════════════ */
const GOOGLE_PLAY_URL = 'https://play.google.com/store/apps/details?id=com.navii.pariyojana';
const LAUNCH_DATE_IST = new Date('2026-10-10T00:00:00+05:30');

function isGooglePlayLive() {
  return true; // App is officially approved and LIVE globally on Google Play Store
}

function initGooglePlayPreReg() {
  const isLive = isGooglePlayLive();
  const bannerCountdownText = document.getElementById('bannerCountdownText');
  const gplayBannerBtn = document.getElementById('gplayBannerBtn');
  const gplayBannerBtnText = document.getElementById('gplayBannerBtnText');
  const heroPrimaryBtn = document.getElementById('heroPrimaryBtn');
  const releaseDownloadBtn = document.getElementById('releaseDownloadBtn');
  const dlApkBtn = document.getElementById('dlApkBtn');
  const dlApkBtnText = document.getElementById('dlApkBtnText');
  const modalLaunchStatus = document.getElementById('modalLaunchStatus');
  const preRegModalTitle = document.getElementById('preRegModalTitle');
  const preRegModalSubtitle = document.getElementById('preRegModalSubtitle');
  const modalDirectLinkBtn = document.getElementById('modalDirectLinkBtn');
  const modalDirectLinkText = document.getElementById('modalDirectLinkText');

  if (isLive) {
    // Live on Google Play Store
    if (bannerCountdownText) bannerCountdownText.textContent = 'NOW LIVE WORLDWIDE';
    if (gplayBannerBtn) {
      gplayBannerBtn.href = GOOGLE_PLAY_URL;
      gplayBannerBtn.target = '_blank';
    }
    if (gplayBannerBtnText) gplayBannerBtnText.textContent = 'Install on Google Play';

    if (heroPrimaryBtn) {
      heroPrimaryBtn.href = GOOGLE_PLAY_URL;
      heroPrimaryBtn.target = '_blank';
      heroPrimaryBtn.innerHTML = `
        <svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor">
          <path d="M3 22V2l18 10L3 22z" />
        </svg>
        Install on Google Play
      `;
    }

    if (releaseDownloadBtn) {
      releaseDownloadBtn.href = GOOGLE_PLAY_URL;
      releaseDownloadBtn.target = '_blank';
      releaseDownloadBtn.innerHTML = `
        <svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor">
          <path d="M3 22V2l18 10L3 22z" />
        </svg>
        <span>Install on Google Play</span>
      `;
    }

    if (dlApkBtn) {
      dlApkBtn.href = GOOGLE_PLAY_URL;
      dlApkBtn.target = '_blank';
    }
    if (dlApkBtnText) dlApkBtnText.textContent = 'Install on Google Play';

    if (modalLaunchStatus) modalLaunchStatus.innerHTML = '<strong style="color:var(--emerald);">🟢 LIVE on Google Play Store</strong>';
    if (preRegModalTitle) preRegModalTitle.textContent = 'Google Play Store Direct Install';
    if (preRegModalSubtitle) preRegModalSubtitle.textContent = 'Pariyojana is live on Google Play! Scan the QR code or tap below.';
    if (modalDirectLinkBtn) {
      modalDirectLinkBtn.href = GOOGLE_PLAY_URL;
      modalDirectLinkBtn.target = '_blank';
    }
    if (modalDirectLinkText) modalDirectLinkText.textContent = 'Install on Google Play';
  } else {
    // Prior to 10 October 2026: Countdown ticker and modal triggers
    if (bannerCountdownText) {
      const now = new Date();
      const diffDays = Math.ceil((LAUNCH_DATE_IST.getTime() - now.getTime()) / (1000 * 60 * 60 * 24));
      bannerCountdownText.textContent = `10 October 2026 (${diffDays} days left)`;
    }

    if (gplayBannerBtn) {
      gplayBannerBtn.addEventListener('click', (e) => {
        e.preventDefault();
        togglePreRegisterModal();
      });
    }

    if (heroPrimaryBtn) {
      heroPrimaryBtn.addEventListener('click', (e) => {
        e.preventDefault();
        togglePreRegisterModal();
      });
    }

    if (releaseDownloadBtn) {
      releaseDownloadBtn.addEventListener('click', (e) => {
        e.preventDefault();
        togglePreRegisterModal();
      });
    }

    if (dlApkBtn) {
      dlApkBtn.addEventListener('click', (e) => {
        e.preventDefault();
        togglePreRegisterModal();
      });
    }

    if (modalLaunchStatus) modalLaunchStatus.innerHTML = '<strong>Unlocks 10 October 2026</strong>';
  }
}

function togglePreRegisterModal() {
  const modal = document.getElementById('preRegisterModal');
  if (!modal) return;
  const isOpen = modal.classList.contains('modal--open');
  if (isOpen) {
    modal.classList.remove('modal--open');
    document.body.style.overflow = '';
  } else {
    modal.classList.add('modal--open');
    document.body.style.overflow = 'hidden';
  }
}

/* ═══════════════════════════════════════════════════════════════════
   DYNAMIC GOOGLE PLAY STORE METADATA FETCHER & AUTO-SYNC ENGINE
   - Auto-fetches live data when user pushes updates or visits website
   - Seamlessly updates version tags, highlights, modals, and changelog
   - 100% resilient with localStorage cache, instant fallback, and live check
═══════════════════════════════════════════════════════════════════ */

const PLAY_STORE_CACHE_KEY = 'pariyojana_playstore_metadata';
const PLAY_STORE_CACHE_TTL_MS = 4 * 60 * 60 * 1000; // Strictly once in 4 hours only (14,400,000 ms)

// Default baseline data (used if offline and no cache yet)
const DEFAULT_PLAY_STORE_DATA = {
  packageName: "com.navii.pariyojana",
  appName: "Pariyojana",
  currentVersion: "1.3.0",
  versionCode: 61,
  updatedDate: "Nov 30, 2026",
  status: "LIVE",
  rating: "5.0",
  downloads: "10+",
  minAndroid: "Android 8.0+ (API 26+)",
  storeUrl: "https://play.google.com/store/apps/details?id=com.navii.pariyojana",
  whatsNew: [
    "🌑 Pure OLED Black Dark Mode & warm Cream-Peach Light Mode across Vault, PIN & Settings.",
    "📱 Redesigned 2×2 Android Home Screen Widget with instant + Capture & crisp stat tiles.",
    "🎛️ Fresh Settings UI/UX with Command ID workspace palettes & cleaner section layout.",
    "🔔 Reliable Alerts & TTS Idea Reminders with Exact-Alarm Permission prompt.",
    "🔐 Fixed RealmeOS / ColorOS PIN & Biometric gray flash with frame-synced FLAG_SECURE."
  ],
  changelogHistory: [
    {
      file: "61.txt",
      title: "What's New in v1.3.0:",
      items: [
        "🌑 Pure OLED Black Dark Mode & warm Cream-Peach Light Mode across Vault, PIN & Settings.",
        "📱 Redesigned 2×2 Android Home Screen Widget with instant + Capture & crisp stat tiles.",
        "🎛️ Fresh Settings UI/UX with Command ID workspace palettes & cleaner section layout.",
        "🔔 Reliable Alerts & TTS Idea Reminders with Exact-Alarm Permission prompt.",
        "🔐 Fixed RealmeOS / ColorOS PIN & Biometric gray flash with frame-synced FLAG_SECURE.",
        "✨ Refined Inspired Minds Orbit & Play Store privacy permission hardening."
      ]
    },
    {
      file: "56.txt",
      title: "What's New in v1.2.2:",
      items: [
        "⚡ Instant Cold Launch — Streamlined bootstrap engine for zero-lag startup.",
        "🎨 Silky Touch & Material Ink — Polished surfaces across all vaults for crisp touch response.",
        "📱 Android 13+ Display Shield — Hardened 3D card physics tuned for high-refresh screens.",
        "🔒 Fortified PIN & Biometrics — Hardened auth lifecycle for seamless, uninterrupted unlock."
      ]
    },
    {
      file: "55.txt",
      title: "v1.2.1 — Notification & Android System Layer",
      items: [
        "• Streak Emergency Mode: escalating alerts before midnight when streak is at risk",
        "• Smart Daily Digest: one expandable morning notification summarising streak, ideas, projects & jobs",
        "• Quick Settings Tile: add to notification shade for instant idea capture",
        "• App Shortcuts: long-press home screen icon for New Idea / My Streak / Projects shortcuts"
      ]
    },
    {
      file: "54.txt",
      title: "What's New in v1.2.0:",
      items: [
        "• Faster app — upgraded core dependencies for speed & stability",
        "• Stronger security — updated cryptographic & Android native layers",
        "• Smoother scrolling — database and cache engine improvements",
        "• Founding Pioneer badge permanently locked for all who claimed it"
      ]
    }
  ]
};

let currentStoreData = Object.assign({}, DEFAULT_PLAY_STORE_DATA);

function applyDynamicStoreData(data) {
  if (!data) return;
  currentStoreData = data;
  const ver = data.currentVersion ? `v${data.currentVersion.replace(/^v/i, '')}` : 'v1.3.0';
  const updatedDate = data.updatedDate || 'Nov 30, 2026';
  const rating = data.rating || '5.0';
  const downloads = data.downloads || '10+';

  // 1. Navbar version tag
  document.querySelectorAll('.nav-version-tag, #navVersionTag').forEach(el => {
    el.textContent = ver;
  });

  // 2. Hero status pill version
  const heroLiveVer = document.getElementById('heroLiveVer');
  if (heroLiveVer) heroLiveVer.textContent = ver;

  // 3. Google Play Hero Card Pills
  const gplayVersionPill = document.getElementById('gplayVersionPill');
  if (gplayVersionPill) gplayVersionPill.textContent = `${ver} Live`;

  const gplayUpdatedPill = document.getElementById('gplayUpdatedPill');
  if (gplayUpdatedPill) gplayUpdatedPill.textContent = `Updated ${updatedDate}`;

  const gplayRatingPill = document.getElementById('gplayRatingPill');
  if (gplayRatingPill) gplayRatingPill.textContent = `★ ${rating} Rated`;

  const gplayDownloadsPill = document.getElementById('gplayDownloadsPill');
  if (gplayDownloadsPill) gplayDownloadsPill.textContent = `${downloads} Installs`;

  // 4. Google Play Sync Banner Status Text
  const gplaySyncVersion = document.getElementById('gplaySyncVersion');
  if (gplaySyncVersion) gplaySyncVersion.textContent = ver;

  const gplaySyncDate = document.getElementById('gplaySyncDate');
  if (gplaySyncDate) gplaySyncDate.textContent = updatedDate;

  const bannerCountdownText = document.getElementById('bannerCountdownText');
  if (bannerCountdownText) bannerCountdownText.textContent = `${ver} NOW LIVE WORLDWIDE`;

  // 5. Button label for What's New
  const gplayChangelogBtnText = document.getElementById('gplayChangelogBtnText');
  if (gplayChangelogBtnText) gplayChangelogBtnText.textContent = `What's New in ${ver}`;

  // 6. Pre-Registration / Store Install Modal details
  const modalAppVersion = document.getElementById('modalAppVersion');
  if (modalAppVersion) modalAppVersion.innerHTML = `<strong>${ver} (Build ${data.versionCode || 57})</strong>`;

  const modalUpdatedDate = document.getElementById('modalUpdatedDate');
  if (modalUpdatedDate) modalUpdatedDate.innerHTML = `<strong>${updatedDate}</strong>`;

  const modalDownloads = document.getElementById('modalDownloads');
  if (modalDownloads) modalDownloads.innerHTML = `<strong>${downloads} Installs</strong>`;

  // 7. Update document title or meta if desired
  const releaseVer = document.getElementById('releaseVersion');
  if (releaseVer) releaseVer.textContent = `${ver} Live`;

  const releaseDate = document.getElementById('releaseDate');
  if (releaseDate) releaseDate.textContent = updatedDate;

  // 8. Re-render modal if open
  const modal = document.getElementById('changelogModal');
  if (modal && modal.classList.contains('modal--open')) {
    renderChangelogModal();
  }
}

async function fetchPlayStoreDynamicData(forceRefresh = false) {
  // Stale-while-revalidate: render cached data immediately, but ALWAYS check for newer
  // app_data.json in the background so website updates appear automatically without waiting 4h.
  let hasFreshCache = false;
  if (!forceRefresh) {
    try {
      const cached = localStorage.getItem(PLAY_STORE_CACHE_KEY);
      if (cached) {
        const parsed = JSON.parse(cached);
        const ageMs = Date.now() - (parsed.timestamp || 0);
        if (parsed.data) {
          applyDynamicStoreData(parsed.data);
        }
        if (parsed.timestamp && ageMs < 60 * 1000) {
          hasFreshCache = true;
        }
      }
    } catch (e) {
      console.warn('[StoreSync] Cache read error:', e);
    }
  }
  if (hasFreshCache && !forceRefresh) {
    return currentStoreData;
  }

  // Endpoints to attempt fetching in order:
  // 1. Same-domain app_data.json
  // 2. GitHub Raw master app_data.json
  const endpoints = [
    `./app_data.json?_t=${Date.now()}`,
    `https://raw.githubusercontent.com/Naveen-21-Cyber/Pariyojana-Mobile-App-/main/website/app_data.json?_t=${Date.now()}`
  ];

  for (const ep of endpoints) {
    try {
      const controller = new AbortController();
      const timeoutId = setTimeout(() => controller.abort(), 4000);
      const res = await fetch(ep, { signal: controller.signal, cache: 'no-store' });
      clearTimeout(timeoutId);
      if (res.ok) {
        const json = await res.json();
        if (json && json.currentVersion) {
          applyDynamicStoreData(json);
          try {
            localStorage.setItem(PLAY_STORE_CACHE_KEY, JSON.stringify({
              timestamp: Date.now(),
              data: json
            }));
          } catch (e) {}
          return json;
        }
      }
    } catch (err) {
      console.debug(`[StoreSync] Endpoint ${ep} note:`, err.message);
    }
  }

  // If endpoints failed, apply current default
  applyDynamicStoreData(currentStoreData);
  return currentStoreData;
}

function showSyncToast(msg) {
  const toast = document.getElementById('storeSyncToast');
  const toastMsg = document.getElementById('storeSyncToastMsg');
  if (!toast) return;
  if (toastMsg) toastMsg.textContent = msg;
  toast.classList.add('toast--show');
  setTimeout(() => {
    toast.classList.remove('toast--show');
  }, 4000);
}

function forceRefreshPlayStoreData() {
  const refreshBtn = document.getElementById('btnCheckUpdates');
  if (refreshBtn) refreshBtn.classList.add('sync-spinning');

  fetchPlayStoreDynamicData(true).then((data) => {
    setTimeout(() => {
      if (refreshBtn) refreshBtn.classList.remove('sync-spinning');
      const ver = data.currentVersion ? `v${data.currentVersion.replace(/^v/i, '')}` : 'v1.2.2';
      showSyncToast(`Play Store Data Updated: ${ver} (${data.updatedDate || 'Live'})`);
    }, 600);
  }).catch(() => {
    if (refreshBtn) refreshBtn.classList.remove('sync-spinning');
  });
}

function initReleaseChangelog() {
  // Apply baseline immediately for instant 0ms visual rendering
  applyDynamicStoreData(DEFAULT_PLAY_STORE_DATA);

  // Trigger dynamic asynchronous fetch from store/json
  fetchPlayStoreDynamicData(false);
}

function escapeHtml(text) {
  if (!text) return '';
  const div = document.createElement('div');
  div.textContent = text;
  return div.innerHTML;
}

function toggleChangelogModal() {
  const modal = document.getElementById('changelogModal');
  if (!modal) return;
  const isOpen = modal.classList.contains('modal--open');
  if (isOpen) {
    modal.classList.remove('modal--open');
    document.body.style.overflow = '';
  } else {
    modal.classList.add('modal--open');
    document.body.style.overflow = 'hidden';
    renderChangelogModal();
  }
}

function renderChangelogModal() {
  const container = document.getElementById('changelogModalContent');
  if (!container) return;

  const data = currentStoreData || DEFAULT_PLAY_STORE_DATA;
  const ver = data.currentVersion ? `v${data.currentVersion.replace(/^v/i, '')}` : 'v1.2.2';
  const updatedDate = data.updatedDate || 'November 2026';
  const whatsNewItems = (data.whatsNew && data.whatsNew.length > 0)
    ? data.whatsNew
    : DEFAULT_PLAY_STORE_DATA.whatsNew;

  let itemsHtml = whatsNewItems.map(item => {
    return `<li>${escapeHtml(item)}</li>`;
  }).join('');

  let historyHtml = '';
  if (data.changelogHistory && Array.isArray(data.changelogHistory) && data.changelogHistory.length > 1) {
    data.changelogHistory.slice(1).forEach(hist => {
      const histTitle = hist.title || 'Archive Release';
      const histList = (hist.items || []).map(it => `<li>${escapeHtml(it)}</li>`).join('');
      historyHtml += `
        <div class="changelog-item">
          <div class="cl-ver-row">
            <div class="cl-title-group">
              <span class="cl-ver-tag">${escapeHtml(histTitle)}</span>
              <span class="cl-current-pill">Archive</span>
            </div>
          </div>
          <ul class="cl-notes-list">
            ${histList}
          </ul>
        </div>
      `;
    });
  }

  container.innerHTML = `
    <div class="changelog-item cl-item--current">
      <div class="cl-ver-row">
        <div class="cl-title-group">
          <span class="cl-ver-tag">${escapeHtml(ver)}</span>
          <span class="cl-current-pill">🟢 Current Official Release</span>
        </div>
        <span class="cl-ver-date">${escapeHtml(updatedDate)}</span>
      </div>
      <ul class="cl-notes-list">
        ${itemsHtml}
      </ul>
      <div class="cl-footer-row">
        <a href="https://play.google.com/store/apps/details?id=com.navii.pariyojana" target="_blank" rel="noopener noreferrer" class="cl-link">
          Install ${escapeHtml(ver)} on Google Play →
        </a>
      </div>
    </div>
    ${historyHtml}
  `;
}

/* ═══════════════════════════════════════════════════════════════════
   7. SIM TAB SWITCHER
═══════════════════════════════════════════════════════════════════ */
function simTab(id) {
  document.querySelectorAll('.sv').forEach(v => v.classList.remove('sv--on'));
  document.querySelectorAll('.stab').forEach(b => b.classList.remove('stab--on'));
  const view = document.getElementById('v-' + id);
  const btn = document.getElementById('t-' + id);
  if (view) view.classList.add('sv--on');
  if (btn) btn.classList.add('stab--on');
}

/* ═══════════════════════════════════════════════════════════════════
   8. FOCUS TIMER DEMO
═══════════════════════════════════════════════════════════════════ */
function initTimerDemo() {
  updateTimerDisplay();
  updateShloka();
}

function setDur(mins) {
  if (timerRunning) return;
  timerTotal = mins * 60;
  timerLeft = timerTotal;
  document.querySelectorAll('.dur').forEach(b => {
    b.classList.toggle('dur--on', b.textContent.trim() === mins + 'm');
  });
  updateTimerDisplay();
}

function toggleTimer() {
  if (timerRunning) { pauseTimer(); } else { startTimer(); }
}

function startTimer() {
  timerRunning = true;
  document.getElementById('playBtn').textContent = '⏸';
  timerInterval = setInterval(() => {
    if (timerLeft > 0) {
      timerLeft--;
      updateTimerDisplay();
    } else {
      clearInterval(timerInterval);
      timerRunning = false;
      document.getElementById('playBtn').textContent = '▶';
      nextShloka();
    }
  }, 1000);
}

function pauseTimer() {
  clearInterval(timerInterval);
  timerRunning = false;
  document.getElementById('playBtn').textContent = '▶';
}

function resetTimer() {
  clearInterval(timerInterval);
  timerRunning = false;
  timerLeft = timerTotal;
  document.getElementById('playBtn').textContent = '▶';
  updateTimerDisplay();
}

function updateTimerDisplay() {
  const m = String(Math.floor(timerLeft / 60)).padStart(2, '0');
  const s = String(timerLeft % 60).padStart(2, '0');
  const el = document.getElementById('timerTime');
  if (el) el.textContent = `${m}:${s}`;

  // Update SVG ring
  const fill = document.getElementById('trFill');
  if (fill) {
    const pct = timerLeft / timerTotal;
    fill.style.strokeDashoffset = 314.16 * (1 - pct);
  }
}

function nextShloka() {
  shlokaIdx = (shlokaIdx + 1) % SHLOKAS.length;
  updateShloka();
}

function updateShloka() {
  const s = SHLOKAS[shlokaIdx];
  const sEl = document.getElementById('svSanskrit');
  const eEl = document.getElementById('svTrans');
  if (sEl) sEl.textContent = s.s;
  if (eEl) eEl.textContent = s.e;
}

/* ═══════════════════════════════════════════════════════════════════
   9. BYOK TOKEN CALC DEMO
═══════════════════════════════════════════════════════════════════ */
function calcTokens() {
  const text = document.getElementById('byokInput')?.value || '';
  const orig = Math.ceil(text.length / 4); // rough token estimate
  const saved_pct = 0.62;
  const compressed = Math.ceil(orig * (1 - saved_pct));
  const saved = orig - compressed;

  const fmt = n => n.toLocaleString() + ' tokens';
  const origEl = document.getElementById('bOrig');
  const compEl = document.getElementById('bComp');
  const savedEl = document.getElementById('bSaved');

  if (origEl) origEl.textContent = fmt(orig);
  if (compEl) compEl.textContent = fmt(compressed);
  if (savedEl) savedEl.textContent = fmt(saved) + ` (${Math.round(saved_pct * 100)}% saved)`;
}

/* ═══════════════════════════════════════════════════════════════════
   10. CONTACT FORM CSRF GUARD
═══════════════════════════════════════════════════════════════════ */
document.addEventListener('DOMContentLoaded', () => {
  const tok = document.getElementById('csrfTokenVal');
  if (tok) {
    const arr = new Uint8Array(16);
    crypto.getRandomValues(arr);
    tok.value = Array.from(arr, b => b.toString(16).padStart(2, '0')).join('');
  }

  // Auto-close success message banner
  const params = new URLSearchParams(window.location.search);
  if (params.get('msg') === 'sent') {
    const banner = document.createElement('div');
    banner.style.cssText = `
      position:fixed;bottom:24px;left:50%;transform:translateX(-50%);
      background:#10B981;color:#fff;padding:14px 28px;border-radius:50px;
      font-weight:700;font-size:0.9rem;z-index:9998;
      box-shadow:0 8px 30px rgba(16,185,129,0.5);
    `;
    banner.textContent = '✅ Message sent successfully! Naveen will respond soon.';
    document.body.appendChild(banner);
    setTimeout(() => banner.remove(), 5000);
  }
});

/* ═══════════════════════════════════════════════════════════════════
   GOOGLE PLAY DYNAMIC LAUNCH DATE REVEAL
   - Official Release Date Reveal / Announcement: 10 October 2026
═══════════════════════════════════════════════════════════════════ */
function initGooglePlayDate() {
  const daysEl = document.getElementById('cdDays');
  const hoursEl = document.getElementById('cdHours');
  const minsEl = document.getElementById('cdMins');
  const secsEl = document.getElementById('cdSecs');
  const subtextEl = document.getElementById('cdSubtext');

  // Official Release Date Reveal: 10 October 2026 00:00:00 IST (UTC+5:30)
  const targetDate = new Date('2026-10-10T00:00:00+05:30');

  function updateCountdown() {
    const now = new Date();
    const diff = targetDate.getTime() - now.getTime();

    if (diff <= 0) {
      if (daysEl) daysEl.textContent = '00';
      if (hoursEl) hoursEl.textContent = '00';
      if (minsEl) minsEl.textContent = '00';
      if (secsEl) secsEl.textContent = '00';
      if (subtextEl) {
        subtextEl.innerHTML = '🎉 <strong>PARIYOJANA has officially launched on the Google Play Store!</strong> Download today on any Android device (Android 10+) to experience complete offline-first privacy, local AES-256 database protection, zero telemetry, and zero subscriptions ($0).';
      }
      return;
    }

    const d = Math.floor(diff / (1000 * 60 * 60 * 24));
    const h = Math.floor((diff / (1000 * 60 * 60)) % 24);
    const m = Math.floor((diff / 1000 / 60) % 60);
    const s = Math.floor((diff / 1000) % 60);

    if (daysEl) daysEl.textContent = String(d).padStart(2, '0');
    if (hoursEl) hoursEl.textContent = String(h).padStart(2, '0');
    if (minsEl) minsEl.textContent = String(m).padStart(2, '0');
    if (secsEl) secsEl.textContent = String(s).padStart(2, '0');
  }

  updateCountdown();
  setInterval(updateCountdown, 1000);

  // Backward compatibility with legacy status chips if present
  const launchDateEl = document.getElementById('gplayLaunchDate');
  const launchSubEl = document.getElementById('gplayLaunchSub');
  const statusChipEl = document.getElementById('gplayStatusChip');
  if (launchDateEl) {
    launchDateEl.textContent = '🟢 Google Play Store: LIVE NOW';
    launchDateEl.classList.add('revealed');
  }
  if (launchSubEl) {
    launchSubEl.textContent = 'Production Release Live · Available Worldwide on Google Play Store.';
  }
  if (statusChipEl) {
    statusChipEl.textContent = '🟢 Live on Google Play';
    statusChipEl.classList.add('gplay-live');
  }
}

/* ═══════════════════════════════════════════════════════════════════
   CINEMA ALIGNED CAPTIONS DATASET (Synchronized with pariyojana.gt.tc)
═══════════════════════════════════════════════════════════════════ */
const CINEMA_CAPTIONS_DATA = {
  film1: {
    title: "PARIYOJANA — Your Vault. Your Rules. (Official Launch)",
    meta: "Official Launch Film · 100% Free ($0) Forever · Indian Software Sovereignty",
    badgeType: "FEATURED · MASTER",
    badgeCc: "● ALIGNED SUBTITLES (EN)",
    captionTime: "00:00 — CORE MISSION",
    liveCaption: "Your intellectual property belongs to you. Zero tracking, zero subscriptions, zero compromises.",
    ytLink: "https://youtu.be/1dJP5K6dsPA",
    cues: [
      { time: "00:00", sec: 0, tag: "Sovereignty", text: "In an era of relentless cloud surveillance and rising subscription fees, your thoughts deserve absolute sanctuary." },
      { time: "00:10", sec: 10, tag: "Architecture", text: "PARIYOJANA is engineered with local-first SQLCipher AES-256 encryption with hardware-backed keys on Android Keystore." },
      { time: "00:22", sec: 22, tag: "Zero SaaS", text: "No accounts, no mandatory telemetry, and no monthly bill. 100% free software sovereignty." },
      { time: "00:35", sec: 35, tag: "AI Freedom", text: "Bring your own free OpenRouter API key. Talk with top-tier AI models without middleman markups." },
      { time: "00:48", sec: 48, tag: "Mission", text: "Your projects. Your research. Your career. Your vault, your rules." }
    ]
  },
  film2: {
    title: "Never Lose a Brilliant Idea Again: The 0.4s Vault",
    meta: "The 0.4s Vault Walkthrough · Instant Capture · Offline-First AES-256 Encryption · BYOK AI",
    badgeType: "TECH DEEP DIVE",
    badgeCc: "● ALIGNED SUBTITLES (EN)",
    captionTime: "00:00 — INSTANT CAPTURE",
    liveCaption: "Instant launch in 0.4 seconds. Capture fleeting inspiration before it fades, stored securely offline.",
    ytLink: "https://youtu.be/jtl-qX0KhoQ",
    cues: [
      { time: "00:00", sec: 0, tag: "Inspiration", text: "When inspiration strikes, you have under one second before the thought begins to slip away." },
      { time: "00:04", sec: 4, tag: "0.4s Launch", text: "PARIYOJANA launches straight into an encrypted capture pad in under 0.4 seconds." },
      { time: "00:10", sec: 10, tag: "Zero Friction", text: "Zero loading screens, zero cloud sync delays, and zero mandatory account logins." },
      { time: "00:16", sec: 16, tag: "Encryption", text: "Instant markdown, voice memos, and hardware-encrypted local storage on Android." },
      { time: "00:22", sec: 22, tag: "Board Workflow", text: "Organize effortlessly into your 6-stage project board without third-party tracking." }
    ]
  },
  film3: {
    title: "PARIYOJANA — Sovereign GRC Compliance Armor (40s 8K Master)",
    meta: "Official Sovereign GRC Compliance Armor · GDPR · DPDPA 2023 · SQLCipher AES-256 · NIST FIPS-204 · OWASP Mobile Top 10",
    badgeType: "SECURITY · 8K MASTER (40s)",
    badgeCc: "● ALIGNED SUBTITLES (EN)",
    captionTime: "00:00 — EU GDPR ART. 25",
    liveCaption: "Your ideas are sovereign property. Pariyojana embeds GDPR Article 25 privacy by design, with zero cloud tracking.",
    ytLink: "https://pariyojana.gt.tc/grc_16_9_1080p.mp4",
    videoFile: "grc_16_9_1080p.mp4",
    cues: [
      { time: "00:00", sec: 0, tag: "EU GDPR Art. 25", text: "Your ideas are sovereign property. Pariyojana embeds GDPR Article 25 privacy by design, with zero cloud tracking." },
      { time: "00:08", sec: 8, tag: "India DPDPA 2023", text: "Built for Indian sovereignty under DPDPA 2023. Full data principal custody, keeping your blueprints 100% offline." },
      { time: "00:16", sec: 16, tag: "SQLCipher & KeyStore", text: "Encrypted at rest with SQLCipher 256-bit AES, and hardware-backed keys locked inside Android KeyStore silicon." },
      { time: "00:24", sec: 24, tag: "NIST FIPS-204 & AI", text: "Hardened with NIST FIPS-204 post-quantum defense and direct BYOK AI sockets, with zero server model training." },
      { time: "00:32", sec: 32, tag: "OWASP Mobile Top 10", text: "Exceeding OWASP Mobile Top 10 standards. Zero subscriptions, zero compromises. Pariyojana: Your vault, your rules." }
    ]
  }
};

/* ═══════════════════════════════════════════════════════════════════
   APPLE CINEMA VIDEO THEATER CONTROLLER & ALIGNED CAPTIONS
═══════════════════════════════════════════════════════════════════ */
function initAppleCinema() {
  const tabButtons = document.querySelectorAll('.cinema-tab-btn');
  const iframe = document.getElementById('cinemaIframe');
  const cinemaVideoEl = document.getElementById('cinemaVideoEl');
  const activeLabel = document.getElementById('cinemaActiveLabel');
  const videoTitle = document.getElementById('cinemaVideoTitle');
  const videoMeta = document.getElementById('cinemaVideoMeta');
  const badgeType = document.getElementById('cinemaBadgeType');
  const badgeCc = document.getElementById('cinemaBadgeCc');
  const captionTime = document.getElementById('cinemaCaptionTime');
  const liveCaptionText = document.getElementById('cinemaLiveCaptionText');
  const captionStrip = document.getElementById('cinemaCaptionStrip');
  const ytLink = document.getElementById('cinemaYtLink');
  const soundBtn = document.getElementById('cinemaSoundBtn');
  const soundIcon = document.getElementById('cinemaSoundIcon');
  const soundText = document.getElementById('cinemaSoundText');
  const ccBtn = document.getElementById('cinemaCcBtn');
  const ccIcon = document.getElementById('cinemaCcIcon');
  const ccText = document.getElementById('cinemaCcText');
  const transcriptBtn = document.getElementById('cinemaTranscriptBtn');
  const transcriptDrawer = document.getElementById('cinemaTranscriptDrawer');
  const transcriptList = document.getElementById('cinemaTranscriptList');
  const unmuteOverlay = document.getElementById('cinemaUnmuteOverlay');

  if (!iframe || tabButtons.length === 0) return;

  let isAudioActive = false;
  let isCcActive = true;
  let currentFilmKey = 'film1';

  function postToYt(func, args = '') {
    try {
      if (iframe && iframe.contentWindow) {
        iframe.contentWindow.postMessage(JSON.stringify({
          event: 'command',
          func: func,
          args: args
        }), '*');
      }
    } catch (e) { }
  }

  function setAudioState(active) {
    isAudioActive = active;
    if (cinemaVideoEl && cinemaVideoEl.style.display !== 'none') {
      cinemaVideoEl.muted = !active;
    }
    if (active) {
      postToYt('unMute');
      postToYt('setVolume', [100]);
      postToYt('playVideo');
      if (cinemaVideoEl && cinemaVideoEl.style.display !== 'none') {
        cinemaVideoEl.muted = false;
        cinemaVideoEl.play().catch(() => {});
      }
      if (soundBtn) soundBtn.classList.add('active');
      if (soundIcon) soundIcon.textContent = '🔊';
      if (soundText) soundText.textContent = 'SOUND ACTIVE 100%';
      if (unmuteOverlay) {
        unmuteOverlay.classList.add('dismissed');
        setTimeout(() => { unmuteOverlay.style.display = 'none'; }, 400);
      }
    } else {
      postToYt('mute');
      if (cinemaVideoEl && cinemaVideoEl.style.display !== 'none') {
        cinemaVideoEl.muted = true;
      }
      if (soundBtn) soundBtn.classList.remove('active');
      if (soundIcon) soundIcon.textContent = '🔇';
      if (soundText) soundText.textContent = 'MUTED · TAP FOR AUDIO 🔊';
      if (unmuteOverlay) {
        unmuteOverlay.style.display = 'flex';
        unmuteOverlay.classList.remove('dismissed');
      }
    }
  }

  // Toggle button in topbar for Sound
  if (soundBtn) {
    soundBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      setAudioState(!isAudioActive);
    });
  }

  // Toggle button in topbar for Closed Captions
  if (ccBtn) {
    ccBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      isCcActive = !isCcActive;
      if (isCcActive) {
        ccBtn.classList.add('active');
        if (ccIcon) ccIcon.textContent = '💬';
        if (ccText) ccText.textContent = 'CC ON';
        if (captionStrip) captionStrip.classList.remove('hidden');
      } else {
        ccBtn.classList.remove('active');
        if (ccIcon) ccIcon.textContent = '💭';
        if (ccText) ccText.textContent = 'CC OFF';
        if (captionStrip) captionStrip.classList.add('hidden');
      }
    });
  }

  // Floating Unmute Overlay Banner
  if (unmuteOverlay) {
    unmuteOverlay.addEventListener('click', (e) => {
      e.stopPropagation();
      setAudioState(true);
    });
  }

  // Render Transcript Cues
  function renderTranscript(filmKey) {
    if (!transcriptList) return;
    const filmData = CINEMA_CAPTIONS_DATA[filmKey] || CINEMA_CAPTIONS_DATA.film1;
    transcriptList.innerHTML = '';

    filmData.cues.forEach((cue) => {
      const card = document.createElement('div');
      card.className = 'transcript-cue-card';
      card.innerHTML = `
        <button class="cue-time-btn" type="button" data-sec="${cue.sec}" title="Seek video to ${cue.time}">
          <span>▶</span> <span>${cue.time}</span>
        </button>
        <div class="cue-content">
          <span class="cue-tag">${cue.tag}</span>
          <p class="cue-speech">${cue.text}</p>
        </div>
      `;

      const seekBtn = card.querySelector('.cue-time-btn');
      if (seekBtn) {
        seekBtn.addEventListener('click', () => {
          if (filmData.videoFile && cinemaVideoEl && cinemaVideoEl.style.display !== 'none') {
            cinemaVideoEl.currentTime = cue.sec;
            cinemaVideoEl.play().catch(() => {});
          } else {
            postToYt('seekTo', [cue.sec, true]);
            postToYt('playVideo');
          }
          setAudioState(true);

          if (liveCaptionText) {
            liveCaptionText.textContent = `"${cue.text}"`;
          }
          if (captionTime) {
            captionTime.textContent = `${cue.time} — ${cue.tag.toUpperCase()}`;
          }

          document.querySelectorAll('.transcript-cue-card').forEach(c => c.style.borderColor = 'rgba(255, 255, 255, 0.05)');
          card.style.borderColor = 'var(--coral)';
        });
      }

      transcriptList.appendChild(card);
    });
  }

  // Transcript Drawer Toggle Button
  if (transcriptBtn && transcriptDrawer) {
    transcriptBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      const isOpen = transcriptDrawer.classList.toggle('open');
      transcriptBtn.classList.toggle('active', isOpen);
      transcriptBtn.setAttribute('aria-expanded', isOpen ? 'true' : 'false');
      transcriptDrawer.setAttribute('aria-hidden', isOpen ? 'false' : 'true');
    });
  }

  // Switch Film
  function switchFilm(btn) {
    if (btn.classList.contains('active')) return;

    tabButtons.forEach(b => {
      b.classList.remove('active');
      b.setAttribute('aria-selected', 'false');
    });

    btn.classList.add('active');
    btn.setAttribute('aria-selected', 'true');

    const filmKey = btn.getAttribute('data-film') || 'film1';
    currentFilmKey = filmKey;
    const filmData = CINEMA_CAPTIONS_DATA[filmKey] || CINEMA_CAPTIONS_DATA.film1;

    const videoId = btn.getAttribute('data-video');
    const title = filmData.title || btn.getAttribute('data-title');
    const meta = filmData.meta || btn.getAttribute('data-meta');
    const link = filmData.ytLink || btn.getAttribute('data-link');

    // Smooth transition
    iframe.style.opacity = '0.3';
    iframe.style.transform = 'scale(0.99)';
    iframe.style.transition = 'all 0.3s ease';

    setTimeout(() => {
      if (filmData.videoFile) {
        iframe.style.display = 'none';
        try { postToYt('stopVideo'); } catch (e) { }
        if (cinemaVideoEl) {
          cinemaVideoEl.style.display = 'block';
          cinemaVideoEl.src = filmData.videoFile;
          cinemaVideoEl.muted = !isAudioActive;
          cinemaVideoEl.play().catch(() => {});
        }
      } else {
        if (cinemaVideoEl) {
          cinemaVideoEl.pause();
          cinemaVideoEl.style.display = 'none';
        }
        iframe.style.display = 'block';
        iframe.src = `https://www.youtube-nocookie.com/embed/${videoId}?autoplay=1&mute=0&enablejsapi=1&playsinline=1&rel=0&modestbranding=1&cc_load_policy=1&hl=en`;
      }
      if (videoTitle) videoTitle.textContent = title;
      if (videoMeta) videoMeta.textContent = meta;
      if (activeLabel) activeLabel.textContent = `PLAYING: ${title.toUpperCase()}`;
      if (badgeType && filmData.badgeType) badgeType.textContent = filmData.badgeType;
      if (badgeCc && filmData.badgeCc) badgeCc.textContent = filmData.badgeCc;
      if (captionTime && filmData.captionTime) captionTime.textContent = filmData.captionTime;
      if (liveCaptionText && filmData.liveCaption) liveCaptionText.textContent = `"${filmData.liveCaption}"`;
      if (ytLink) ytLink.href = link;

      renderTranscript(filmKey);

      iframe.style.opacity = '1';
      iframe.style.transform = 'scale(1)';

      setTimeout(() => {
        setAudioState(true);
      }, 500);
    }, 280);
  }

  tabButtons.forEach(btn => {
    btn.addEventListener('click', () => switchFilm(btn));
  });

  // Initial render of transcript for film1
  renderTranscript('film1');

  // Expose global helper to unmute on user interaction
  window.pariyojanaCinema = {
    unmute: () => setAudioState(true),
    mute: () => setAudioState(false),
    switchFilm: (key) => {
      const target = document.querySelector(`.cinema-tab-btn[data-film="${key}"]`);
      if (target) switchFilm(target);
    }
  };
}

/* ═══════════════════════════════════════════════════════════════════
   PRE-REGISTER TOAST NOTIFICATION
═══════════════════════════════════════════════════════════════════ */
function initPreRegisterModal() {
  const btn = document.getElementById('preRegisterBtn');
  if (!btn) return;

  btn.addEventListener('click', () => {
    if (isGooglePlayLive()) {
      window.open(GOOGLE_PLAY_URL, '_blank', 'noopener,noreferrer');
      return;
    }
    togglePreRegisterModal();
    let toast = document.querySelector('.preregister-toast');
    if (!toast) {
      toast = document.createElement('div');
      toast.className = 'preregister-toast';
      toast.innerHTML = `
        <div class="toast-icon">🚀</div>
        <div class="toast-content">
          <h5>Priority Store Access Activated!</h5>
          <p>You'll receive an instant notification the second Pariyojana launches publicly on Google Play.</p>
        </div>
      `;
      document.body.appendChild(toast);
    }

    toast.classList.add('show');
    btn.innerHTML = `
      <svg width="18" height="18" viewBox="0 0 24 24" fill="#10B981">
        <path d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm-2 15l-5-5 1.41-1.41L10 14.17l7.59-7.59L19 8l-9 9z"/>
      </svg>
      <span>Notification Active ✓</span>
    `;
    btn.style.borderColor = '#10B981';
    btn.style.color = '#10B981';

    setTimeout(() => {
      toast.classList.remove('show');
    }, 4500);
  });
}

/* ═══════════════════════════════════════════════════════════════════
   APPLE KEYNOTE TEXT SCRUBBING
═══════════════════════════════════════════════════════════════════ */
/* ═══════════════════════════════════════════════════════════════════
   APPLE KEYNOTE TEXT SCRUBBING (Hardware & Mobile Optimized)
═══════════════════════════════════════════════════════════════════ */
function initAppleTextScrub() {
  const scrubTargets = document.querySelectorAll('.apple-scrub-text');
  if (!scrubTargets.length) return;

  const isTouch = window.matchMedia && window.matchMedia('(hover: none)').matches;

  scrubTargets.forEach(el => {
    if (el.dataset.scrubbed) return;
    el.dataset.scrubbed = 'true';
    const rawText = el.textContent.trim();
    if (!rawText) return;
    const words = rawText.split(/\s+/);
    el.innerHTML = words.map(word => {
      const isAccent = word.includes('Pariyojana') || word.includes('100%') || word.includes('India') || word.includes('BYOK') || word.includes('Sovereignty');
      return `<span class="apple-scrub-word ${isAccent ? 'accent-target' : ''} ${isTouch ? (isAccent ? 'lit-accent' : 'lit') : ''}">${word}</span>`;
    }).join(' ');
  });

  if (isTouch) {
    // Mobile/touch device: keep words lit immediately without scroll listener overhead
    return;
  }

  let scrubTicking = false;
  function updateScrubWords() {
    const vh = window.innerHeight;
    scrubTargets.forEach(parent => {
      const pRect = parent.getBoundingClientRect();
      if (pRect.bottom < 0 || pRect.top > vh) return; // Skip offscreen paragraphs

      const words = parent.querySelectorAll('.apple-scrub-word');
      words.forEach(word => {
        const rect = word.getBoundingClientRect();
        if (rect.top < vh * 0.88 && rect.bottom > vh * 0.12) {
          if (word.classList.contains('accent-target')) {
            word.classList.add('lit-accent');
          } else {
            word.classList.add('lit');
          }
        } else {
          word.classList.remove('lit', 'lit-accent');
        }
      });
    });
    scrubTicking = false;
  }

  function onScrollOrResize() {
    if (!scrubTicking) {
      requestAnimationFrame(updateScrubWords);
      scrubTicking = true;
    }
  }

  window.addEventListener('scroll', onScrollOrResize, { passive: true });
  window.addEventListener('resize', onScrollOrResize, { passive: true });
  setTimeout(updateScrubWords, 120);
}

/* ═══════════════════════════════════════════════════════════════════
   3D CARD PERSPECTIVE TILT & FLASHLIGHT SHEEN (Touch Bypassed)
═══════════════════════════════════════════════════════════════════ */
function init3DCardTilt() {
  if (window.matchMedia && window.matchMedia('(hover: none)').matches) {
    // Touch/Mobile: bypass per-pixel mousemove listener for 120fps fluid scrolling
    return;
  }

  const cards = document.querySelectorAll('.gplay-hero-card, .cinema-theater-frame, .feat-card, .bento-card, .explain-card, .why-card, .who-card, .live-release-card');
  if (!cards.length) return;

  cards.forEach(card => {
    card.addEventListener('mousemove', (e) => {
      const rect = card.getBoundingClientRect();
      const x = e.clientX - rect.left;
      const y = e.clientY - rect.top;

      card.style.setProperty('--mouse-x', `${x}px`);
      card.style.setProperty('--mouse-y', `${y}px`);

      const centerX = rect.width / 2;
      const centerY = rect.height / 2;

      const rotateX = ((y - centerY) / centerY) * -2.2;
      const rotateY = ((x - centerX) / centerX) * 2.2;

      card.style.transform = `perspective(1000px) rotateX(${rotateX}deg) rotateY(${rotateY}deg) translateY(-4px)`;
    });

    card.addEventListener('mouseleave', () => {
      card.style.transform = 'perspective(1000px) rotateX(0deg) rotateY(0deg) translateY(0)';
      card.style.removeProperty('--mouse-x');
      card.style.removeProperty('--mouse-y');
    });
  });
}

/* ═══════════════════════════════════════════════════════════════════
   HERO DEVICE INTERACTIVE SCREEN TABS & GLARE SWEEP
═══════════════════════════════════════════════════════════════════ */
function initHeroScreenTabs() {
  const tabs = document.querySelectorAll('.screen-tab');
  const img = document.getElementById('heroPhoneImg');
  const glare = document.querySelector('.apple-device-glare');
  if (!tabs.length || !img) return;

  let currentTabIdx = 0;
  let autoCycleTimer = null;

  function switchHeroScreen(index) {
    if (!tabs[index]) return;

    tabs.forEach(t => t.classList.remove('active'));
    const activeTab = tabs[index];
    activeTab.classList.add('active');

    const newSrc = activeTab.getAttribute('data-img');
    const newAlt = activeTab.getAttribute('data-alt');

    // Trigger Apple optical glare sweep on the device glass
    if (glare) {
      glare.classList.remove('glare-sweep');
      void glare.offsetWidth; // Force DOM reflow
      glare.classList.add('glare-sweep');
    }

    img.style.opacity = '0.2';
    img.style.transform = 'scale(0.98)';

    setTimeout(() => {
      img.src = newSrc;
      if (newAlt) img.alt = newAlt;
      img.style.opacity = '1';
      img.style.transform = 'scale(1)';
    }, 180);

    currentTabIdx = index;
  }

  function startAutoCycle() {
    if (autoCycleTimer) clearInterval(autoCycleTimer);
    autoCycleTimer = setInterval(() => {
      const nextIdx = (currentTabIdx + 1) % tabs.length;
      switchHeroScreen(nextIdx);
    }, 3200);
  }

  tabs.forEach((tab, idx) => {
    tab.addEventListener('click', () => {
      switchHeroScreen(idx);
      startAutoCycle(); // Reset timer so it continues seamlessly
    });
  });

  // Start automatic slideshow cycling across screens
  startAutoCycle();
}

/* ═══════════════════════════════════════════════════════════════════
   APPLE CINEMATIC INTRO PRELOADER (backupmast.html)
   Pixel-perfect responsive scaling, soundtrack auto-sync,
   instant "Enter Vault" skip, and seamless navbar reveal
═══════════════════════════════════════════════════════════════════ */
function initAppleIntro() {
  const intro = document.getElementById('appleIntro');
  const vp = document.getElementById('introViewport');
  const skipBtn = document.getElementById('introSkipBtn');

  if (!intro || !vp) return;

  // Responsive scaling: full-screen native layout on <= 768px, pixel-perfect 1920x1080 scale on desktop
  function resizeViewport() {
    if (window.innerWidth <= 768) {
      vp.style.transform = 'none';
      vp.classList.add('mobile-viewport');
    } else {
      vp.classList.remove('mobile-viewport');
      const scale = Math.min(window.innerWidth / 1920, window.innerHeight / 1080);
      vp.style.transform = `scale(${scale})`;
    }
  }

  resizeViewport();
  window.addEventListener('resize', resizeViewport, { passive: true });
  window.addEventListener('orientationchange', resizeViewport, { passive: true });

  let dismissed = false;

  function dismissIntro() {
    if (dismissed) return;
    dismissed = true;

    // Trigger overlay fade-out and scale transition
    intro.classList.add('dismissed');

    // Unlock body scroll and reveal liquid navbar
    document.body.classList.remove('intro-locked');
    document.documentElement.style.overflow = '';

    // Trigger 5-second live Play Store celebration & confetti
    setTimeout(() => {
      triggerLaunchCelebration();
    }, 300);

    // Unmute cinema video as user performed entry gesture
    setTimeout(() => {
      if (window.pariyojanaCinema && typeof window.pariyojanaCinema.unmute === 'function') {
        window.pariyojanaCinema.unmute();
      }
    }, 600);

    // Remove element after transition completes to preserve performance
    setTimeout(() => {
      intro.style.display = 'none';
    }, 850);
  }

  // Skip button ("Enter Vault →") supporting both click and touch
  if (skipBtn) {
    const handleSkip = (e) => {
      e.preventDefault();
      e.stopPropagation();
      dismissIntro();
    };
    skipBtn.addEventListener('click', handleSkip);
    skipBtn.addEventListener('touchend', handleSkip);
  }

  // Escape key also dismisses
  window.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' || e.key === ' ') {
      if (!dismissed) dismissIntro();
    }
  });

  // Auto-dismiss when the 8-second sequence completes (at 8.2s)
  setTimeout(() => {
    dismissIntro();
  }, 8200);
}

/* ═══════════════════════════════════════════════════════════════════
   HERO DEVICE DISPLAY (No Tilt — Perfectly Upright & Flat)
═══════════════════════════════════════════════════════════════════ */
function init3DHeroDevice() {
  const heroWrapper = document.getElementById('heroMockup');
  const phone = document.querySelector('.apple-device-frame');
  const glare = document.querySelector('.apple-device-glare');
  if (!heroWrapper || !phone) return;

  // Phone sits completely steady and flat (no tilt)
  phone.style.transform = 'none';

  heroWrapper.addEventListener('mousemove', (e) => {
    // Only move subtle optical lens reflection if available, no 3D phone tilting
    if (glare) {
      const rect = heroWrapper.getBoundingClientRect();
      const x = e.clientX - rect.left;
      const y = e.clientY - rect.top;
      const glareX = ((x / rect.width) * 100).toFixed(1);
      const glareY = ((y / rect.height) * 100).toFixed(1);
      glare.style.background = `radial-gradient(circle at ${glareX}% ${glareY}%, rgba(255,255,255,0.3) 0%, transparent 60%)`;
      glare.style.opacity = '0.85';
    }
  });

  heroWrapper.addEventListener('mouseleave', () => {
    if (glare) {
      glare.style.opacity = '0';
    }
  });
}

/* ═══════════════════════════════════════════════════════════════════
   KEYSAFE HARDWARE ENCLAVE SIMULATOR HANDSHAKE (#ai-security)
═══════════════════════════════════════════════════════════════════ */
function initEnclaveSimulator() {
  const testBtn = document.getElementById('enclaveTestBtn');
  const sensorRing = document.getElementById('monolithSensorRing');
  const feedback = document.getElementById('enclaveFeedback');
  if (!testBtn || !sensorRing || !feedback) return;

  testBtn.addEventListener('click', () => {
    // Stage 1: Active Handshake In Progress
    sensorRing.classList.add('verifying');
    testBtn.disabled = true;
    feedback.innerHTML = '<span class="ef-dot" style="background:#00E5FF;box-shadow:0 0 10px #00E5FF"></span><span class="ef-text" style="color:#00E5FF">Executing TEE Cryptographic Key Handshake...</span>';

    setTimeout(() => {
      // Stage 2: Handshake Success
      feedback.innerHTML = '<span class="ef-dot" style="background:#10B981;box-shadow:0 0 12px #10B981"></span><span class="ef-text" style="color:#10B981">⚡ [TEE VERIFIED] AES-256 SQLCipher Ciphertext Generated · Local Latency: 0.04ms · Zero External Network Packets.</span>';

      setTimeout(() => {
        // Stage 3: Return to Normal Standby
        sensorRing.classList.remove('verifying');
        testBtn.disabled = false;
        feedback.innerHTML = '<span class="ef-dot"></span><span class="ef-text">Hardware TEE Standby · 100% Cryptographic Isolation Active</span>';
      }, 4200);
    }, 450);
  });
}

/* ═══════════════════════════════════════════════════════════════════
   KEYNOTE STAT COUNTERS & NUMERIC INCREMENT ON SCROLL
═══════════════════════════════════════════════════════════════════ */
function initKeynoteStatCounters() {
  const metrics = document.querySelectorAll('.metric-val, .spec-number');
  if (!metrics.length || typeof IntersectionObserver === 'undefined') return;

  const observer = new IntersectionObserver((entries, obs) => {
    entries.forEach(entry => {
      if (entry.isIntersecting) {
        entry.target.classList.add('counted');
        entry.target.style.transition = 'transform 0.6s var(--apple-spring)';
        entry.target.style.transform = 'scale(1.08)';
        setTimeout(() => {
          entry.target.style.transform = 'scale(1)';
        }, 300);
        obs.unobserve(entry.target);
      }
    });
  }, { threshold: 0.5 });

  metrics.forEach(m => observer.observe(m));
}

/* ═══════════════════════════════════════════════════════════════════
   TOP READING SCROLL PROGRESS LASER LINE (rAF Throttled)
═══════════════════════════════════════════════════════════════════ */
function initNavScrollProgress() {
  const bar = document.getElementById('navScrollProgress');
  if (!bar) return;

  let ticking = false;
  function updateProgress() {
    const total = document.documentElement.scrollHeight - window.innerHeight;
    if (total > 0) {
      const progress = Math.min(100, Math.max(0, (window.scrollY / total) * 100));
      bar.style.width = `${progress}%`;
    }
    ticking = false;
  }

  window.addEventListener('scroll', () => {
    if (!ticking) {
      requestAnimationFrame(updateProgress);
      ticking = true;
    }
  }, { passive: true });
}



/* ═══════════════════════════════════════════════════════════════════
   BYOK LIVE AI TOKEN STREAM TERMINAL
═══════════════════════════════════════════════════════════════════ */
function initByokStreamingDemo() {
  const streamBtn = document.getElementById('streamPromptBtn');
  const streamBox = document.getElementById('byokTokenStream');
  const streamContent = document.getElementById('byokStreamContent');
  if (!streamBtn || !streamBox || !streamContent) return;

  const mockResponse = [
    'PARIYOJANA', 'Zero-Trust', 'Architecture', 'Analysis:\n',
    '1.', 'Local-Only', 'Data', 'Persistence:', 'All', 'drift', 'records', 'are', 'encrypted', 'at-rest', 'using', 'SQLCipher', 'AES-256-GCM.',
    '2.', 'Hardware', 'Keystore:', 'Android', 'TEE', 'wraps', 'the', 'database', 'passphrase.', 'Zero', 'external', 'telemetry', 'detected.',
    '3.', 'BYOK', 'Integration:', 'Prompts', 'dispatch', 'directly', 'to', 'OpenRouter', 'without', 'intermediary', 'logging.', 'Result:', '100%', 'Cryptographic', 'Sovereignty', 'Preserved.'
  ];

  let isStreaming = false;

  streamBtn.addEventListener('click', () => {
    if (isStreaming) return;
    isStreaming = true;
    streamBox.style.display = 'block';
    streamContent.textContent = '';
    streamBtn.disabled = true;

    let idx = 0;
    const interval = setInterval(() => {
      if (idx < mockResponse.length) {
        streamContent.textContent += (idx === 0 ? '' : ' ') + mockResponse[idx];
        idx++;
      } else {
        clearInterval(interval);
        isStreaming = false;
        streamBtn.disabled = false;
      }
    }, 45);
  });
}

/* ═══════════════════════════════════════════════════════════════════
   DEVELOPER TERMINAL CLONE COMMAND CLIPBOARD COPY
═══════════════════════════════════════════════════════════════════ */
function initDevCloneCopy() {
  const cloneBtn = document.getElementById('devCloneBtn');
  const feedback = document.getElementById('devCloneFeedback');
  if (!cloneBtn) return;

  cloneBtn.addEventListener('click', () => {
    const cmd = 'PariyojanaOfficial2026@gmail.com';
    navigator.clipboard.writeText(cmd).then(() => {
      if (feedback) {
        feedback.textContent = '✅ Copied!';
        setTimeout(() => {
          feedback.textContent = '📋 Copy Email';
        }, 2200);
      }
    }).catch(() => { });
  });
}

/* ═══════════════════════════════════════════════════════════════════
   5-SECOND GOOGLE PLAY CELEBRATION TOAST & CONFETTI ENGINE
═══════════════════════════════════════════════════════════════════ */
let celebrationTriggered = false;

function initLaunchCelebration() {
  // If Apple intro is already dismissed or doesn't exist, trigger celebration promptly
  const intro = document.getElementById('appleIntro');
  if (!intro || intro.classList.contains('dismissed')) {
    setTimeout(triggerLaunchCelebration, 600);
  }

  // Keyboard shortcut: Escape closes active modals
  window.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      const gModal = document.getElementById('preRegisterModal');
      if (gModal && gModal.classList.contains('modal--open')) {
        togglePreRegisterModal();
      }
      const chModal = document.getElementById('changelogModal');
      if (chModal && chModal.classList.contains('modal--open')) {
        toggleChangelogModal();
      }
    }
  });
}

function triggerLaunchCelebration() {
  if (celebrationTriggered) return;
  celebrationTriggered = true;

  const toast = document.getElementById('liveCelebrationToast');
  const closeBtn = document.getElementById('lctCloseBtn');
  const canvas = document.getElementById('celebrationCanvas');

  if (toast) {
    // Reveal top celebratory capsule
    setTimeout(() => {
      toast.classList.add('show');
    }, 150);

    // Auto-dismiss after exactly 5.2 seconds
    const hideTimeout = setTimeout(() => {
      dismissCelebration();
    }, 5200);

    function dismissCelebration() {
      clearTimeout(hideTimeout);
      toast.classList.remove('show');
      toast.classList.add('hide');
      if (canvas) canvas.classList.add('fade-out');
    }

    if (closeBtn) {
      closeBtn.addEventListener('click', (e) => {
        e.preventDefault();
        e.stopPropagation();
        dismissCelebration();
      });
    }
  }

  // Launch vibrant hardware-accelerated confetti burst
  if (canvas) {
    startConfettiBurst(canvas, 5000);
  }
}

let activeConfettiAnim = null;

function startConfettiBurst(canvas, durationMs = 5000) {
  if (!canvas) return;
  const ctx = canvas.getContext('2d');
  if (!ctx) return;

  // Cancel any previous loop to eliminate lag
  if (activeConfettiAnim) {
    cancelAnimationFrame(activeConfettiAnim);
    activeConfettiAnim = null;
  }

  // Cap canvas to window size without high-DPR buffer bloat for 120fps performance
  canvas.width = window.innerWidth;
  canvas.height = window.innerHeight;
  canvas.classList.remove('fade-out');

  const colors = ['#FF522B', '#FF7043', '#10B981', '#38BDF8', '#FBBF24', '#A855F7', '#EC4899', '#FFFFFF'];
  const particles = [];
  const isMobile = window.innerWidth <= 600;
  const particleCount = isMobile ? 22 : 40;

  for (let i = 0; i < particleCount; i++) {
    particles.push({
      x: Math.random() * canvas.width,
      y: Math.random() * -canvas.height * 0.35,
      w: 8 + Math.random() * 8,
      h: 5 + Math.random() * 5,
      color: colors[Math.floor(Math.random() * colors.length)],
      vx: (Math.random() - 0.5) * 3.5,
      vy: 2.2 + Math.random() * 3.8,
      rotation: Math.random() * 360,
      vRotation: (Math.random() - 0.5) * 6,
      wobble: Math.random() * 10,
      vWobble: 0.05 + Math.random() * 0.06,
      opacity: 1
    });
  }

  const startTime = performance.now();

  function render(now) {
    const elapsed = now - startTime;
    ctx.clearRect(0, 0, canvas.width, canvas.height);

    if (elapsed > durationMs) {
      canvas.classList.add('fade-out');
      setTimeout(() => {
        if (activeConfettiAnim) cancelAnimationFrame(activeConfettiAnim);
        activeConfettiAnim = null;
        ctx.clearRect(0, 0, canvas.width, canvas.height);
      }, 500);
      return;
    }

    const fadeProgress = elapsed > durationMs - 1000 ? (durationMs - elapsed) / 1000 : 1;

    for (const p of particles) {
      p.x += p.vx + Math.sin(p.wobble) * 1.2;
      p.y += p.vy;
      p.wobble += p.vWobble;
      p.rotation += p.vRotation;

      if (p.y > canvas.height + 20 && elapsed < durationMs - 1200) {
        p.y = -15;
        p.x = Math.random() * canvas.width;
      }

      ctx.save();
      ctx.globalAlpha = Math.max(0, fadeProgress * p.opacity);
      ctx.translate(p.x, p.y);
      ctx.rotate((p.rotation * Math.PI) / 180);
      ctx.fillStyle = p.color;
      ctx.fillRect(-p.w / 2, -p.h / 2, p.w, p.h);
      ctx.restore();
    }

    activeConfettiAnim = requestAnimationFrame(render);
  }

  activeConfettiAnim = requestAnimationFrame(render);
}

/* ═══════════════════════════════════════════════════════════════════
   15. CONTACT FORM SECURITY & HOURLY RATE LIMITING (5 PER HOUR)
═══════════════════════════════════════════════════════════════════ */
const CONTACT_RATE_KEY = 'pariyojana_contact_rate_limit_v1';
const MAX_HOURLY_SUBMISSIONS = 5;
const HOURLY_WINDOW_MS = 60 * 60 * 1000; // 1 hour
const COOLDOWN_INTERVAL_MS = 10 * 1000;   // 10 sec anti-double-click

function getRecentContactSubmissions() {
  try {
    const raw = localStorage.getItem(CONTACT_RATE_KEY);
    if (!raw) return [];
    const timestamps = JSON.parse(raw);
    if (!Array.isArray(timestamps)) return [];
    const now = Date.now();
    const valid = timestamps.filter(t => typeof t === 'number' && now - t < HOURLY_WINDOW_MS);
    if (valid.length !== timestamps.length) {
      localStorage.setItem(CONTACT_RATE_KEY, JSON.stringify(valid));
    }
    return valid;
  } catch (e) {
    return [];
  }
}

function recordContactSubmission() {
  try {
    const valid = getRecentContactSubmissions();
    valid.push(Date.now());
    localStorage.setItem(CONTACT_RATE_KEY, JSON.stringify(valid));
  } catch (e) { }
}

function checkContactRateLimit() {
  const valid = getRecentContactSubmissions();
  const now = Date.now();

  // Check 5 submissions per hour
  if (valid.length >= MAX_HOURLY_SUBMISSIONS) {
    const oldest = valid[0];
    const msRemaining = HOURLY_WINDOW_MS - (now - oldest);
    const minRemaining = Math.max(1, Math.ceil(msRemaining / 60000));
    return {
      allowed: false,
      remaining: 0,
      waitMinutes: minRemaining,
      reason: `Hourly rate limit reached (5/5 submissions used). For security, please wait ${minRemaining} minute${minRemaining > 1 ? 's' : ''} before sending another message.`
    };
  }

  // Check rapid-fire cooldown
  if (valid.length > 0) {
    const newest = valid[valid.length - 1];
    const diff = now - newest;
    if (diff < COOLDOWN_INTERVAL_MS) {
      const secRemaining = Math.ceil((COOLDOWN_INTERVAL_MS - diff) / 1000);
      return {
        allowed: false,
        remaining: MAX_HOURLY_SUBMISSIONS - valid.length,
        waitMinutes: 0,
        reason: `Please wait ${secRemaining}s before sending another message.`
      };
    }
  }

  return {
    allowed: true,
    remaining: MAX_HOURLY_SUBMISSIONS - valid.length,
    waitMinutes: 0
  };
}

function initContactForm() {
  const form = document.getElementById('contactForm');
  const successState = document.getElementById('contactSuccessState');
  const resetBtn = document.getElementById('contactResetBtn');
  const submitBtn = document.getElementById('contactSubmitBtn');
  const submitBtnText = document.getElementById('contactSubmitBtnText');
  const alertBox = document.getElementById('contactSecurityAlert');
  const rateBadge = document.getElementById('contactRateBadge');
  const rateText = document.getElementById('crbText');

  if (!form) return;

  let formInteractStartTime = null;

  function showAlert(message, isWarning = false) {
    if (!alertBox) return;
    alertBox.textContent = message;
    alertBox.className = isWarning ? 'contact-security-alert warning' : 'contact-security-alert';
    alertBox.style.display = 'block';
  }

  function hideAlert() {
    if (!alertBox) return;
    alertBox.style.display = 'none';
  }

  function updateRateUI() {
    const status = checkContactRateLimit();
    if (rateText) {
      if (status.remaining <= 0) {
        rateText.textContent = `Hourly limit reached (0/5 left) · Resets in ${status.waitMinutes}m`;
        if (rateBadge) rateBadge.classList.add('limited');
      } else {
        rateText.textContent = `Security: ${status.remaining} of 5 submissions available this hour · Anti-Spam Protected`;
        if (rateBadge) rateBadge.classList.remove('limited');
      }
    }
    if (submitBtn && status.remaining <= 0) {
      submitBtn.disabled = true;
      if (submitBtnText) submitBtnText.textContent = `Rate Limited (${status.waitMinutes}m)`;
    } else if (submitBtn && !submitBtn.dataset.busy) {
      submitBtn.disabled = false;
      if (submitBtnText) submitBtnText.textContent = 'Send Message';
    }
    return status;
  }

  // Track human interaction time
  form.addEventListener('focusin', () => {
    if (!formInteractStartTime) formInteractStartTime = Date.now();
  }, { once: true });

  // Update initial rate limit UI
  updateRateUI();

  function showSuccess() {
    form.style.display = 'none';
    if (successState) {
      successState.style.display = 'flex';
      successState.scrollIntoView({ behavior: 'smooth', block: 'center' });
      const canvas = document.getElementById('celebrationCanvas') || document.getElementById('liveConfettiCanvas');
      if (canvas && typeof startConfettiBurst === 'function') {
        startConfettiBurst(canvas, 3200);
      }
    }
  }

  // Check if landing via FormSubmit redirect (_next parameter: ?msg=sent)
  if (window.location.search.includes('msg=sent')) {
    recordContactSubmission();
    updateRateUI();
    showSuccess();
  }

  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    hideAlert();

    // 1. Check Hourly Rate Limit (5 per hour)
    const rateStatus = checkContactRateLimit();
    if (!rateStatus.allowed) {
      showAlert(`🛡️ ${rateStatus.reason}`, true);
      updateRateUI();
      return;
    }

    // 2. Anti-Spam Bot Trap (Honeypot)
    const honey = form.querySelector('input[name="_honey"]')?.value;
    if (honey && honey.trim().length > 0) {
      // Silently reject bot without forwarding
      console.warn('Bot trap triggered. Message discarded.');
      form.reset();
      showSuccess();
      return;
    }

    // 3. Timing Trap (prevent automated headless script submits < 1.4s)
    if (formInteractStartTime && Date.now() - formInteractStartTime < 1400) {
      showAlert('🛡️ Transmission rejected: Submission was too fast. Please take your time to fill the form.', true);
      return;
    }

    // 4. Input Sanitization & Anti-Header Injection
    const nameInput = document.getElementById('userName');
    const emailInput = document.getElementById('userEmail');
    const msgInput = document.getElementById('userMsg');

    const rawName = (nameInput?.value || '').trim();
    const rawEmail = (emailInput?.value || '').trim();
    const rawMsg = (msgInput?.value || '').trim();

    // Prevent SMTP CRLF injection
    if (/[\r\n]/.test(rawName) || /[\r\n]/.test(rawEmail)) {
      showAlert('🛡️ Security Error: Invalid characters detected in name or email fields.', false);
      return;
    }

    // Strict Email Format
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
    if (!emailRegex.test(rawEmail)) {
      showAlert('Please enter a valid email address so officials can respond.', false);
      if (emailInput) emailInput.focus();
      return;
    }

    // Minimum & Maximum Message Length
    if (rawMsg.length < 10) {
      showAlert('Please provide a message with at least 10 characters so officials can assist you.', false);
      if (msgInput) msgInput.focus();
      return;
    }

    // Sanitize input values
    if (nameInput) nameInput.value = rawName.replace(/[<>]/g, '').slice(0, 80);
    if (emailInput) emailInput.value = rawEmail.slice(0, 120);
    if (msgInput) msgInput.value = rawMsg.replace(/<script\b[^<]*(?:(?!<\/script>)<[^<]*)*<\/script>/gi, '').slice(0, 2000);

    // Set UI loading state
    if (submitBtn) {
      submitBtn.disabled = true;
      submitBtn.dataset.busy = 'true';
    }
    if (submitBtnText) submitBtnText.textContent = 'Transmitting to Officials...';

    const formData = new FormData(form);

    try {
      // Submit via FormSubmit AJAX endpoint
      const response = await fetch('https://formsubmit.co/ajax/pariyojanaofficial2026@gmail.com', {
        method: 'POST',
        headers: {
          'Accept': 'application/json'
        },
        body: formData
      });

      const data = await response.json().catch(() => null);

      if (response.ok && data && (data.success === 'true' || data.success === true)) {
        recordContactSubmission();
        form.reset();
        hideAlert();
        showSuccess();
      } else if (data && data.message && data.message.includes('Activation')) {
        showAlert('⚠️ Form Activation Required: FormSubmit sent an activation link to officials. Submissions will resume shortly.', true);
      } else {
        // Fallback to native form submission
        recordContactSubmission();
        form.submit();
      }
    } catch (err) {
      console.warn('FormSubmit AJAX fallback initiated:', err);
      recordContactSubmission();
      form.submit();
    } finally {
      if (submitBtn) {
        delete submitBtn.dataset.busy;
        submitBtn.disabled = false;
      }
      if (submitBtnText) submitBtnText.textContent = 'Send Message';
      updateRateUI();
    }
  });

  if (resetBtn) {
    resetBtn.addEventListener('click', () => {
      if (successState) successState.style.display = 'none';
      form.style.display = 'block';
      form.reset();
      hideAlert();
      updateRateUI();
      formInteractStartTime = null;
      const firstInput = form.querySelector('input[name="name"]');
      if (firstInput) firstInput.focus();
    });
  }
}
