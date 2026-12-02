/* Synced from mydailyhadith-frontend by mdr-landing/scripts/sync-design.py. */
import React, { useCallback, useEffect, useState } from 'react';
import momentHijri from 'moment-hijri';
import useAutoRefresh from '../hooks/useAutoRefresh';

const home = 'https://mydailyreminder.ca';
const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
export const isDisplayMode = new URLSearchParams(window.location.search).get('display') === '1';

export function savedLanguage() {
  return localStorage.getItem('language') === 'French' ? 'French' : 'English';
}

export default function Reader({
  name, icon, title, emailTitle, sister, source, support,
  language, setLanguage, fetchReading, subscribe, children,
}) {
  const french = language === 'French';
  const locale = french ? 'fr' : 'en';
  const [request, setRequest] = useState(null);
  const [attempt, setAttempt] = useState(0);
  const [email, setEmail] = useState('');
  const [subscription, setSubscription] = useState({ pending: false, error: false, message: '' });
  const [isScrolling, setIsScrolling] = useState(() => {
    const saved = localStorage.getItem('displayAutoScroll');
    return saved === null ? !window.matchMedia?.('(prefers-reduced-motion: reduce)').matches : saved === 'true';
  });
  const [fullscreen, setFullscreen] = useState(false);
  const [fullscreenError, setFullscreenError] = useState(false);
  const current = request?.language === language && request.attempt === attempt ? request : null;
  const retry = useCallback(() => setAttempt((previous) => previous + 1), []);

  const today = new Date();
  const date = today.toLocaleDateString(locale, {
    weekday: 'long', year: 'numeric', month: 'long', day: 'numeric',
  });
  const hijriDate = momentHijri(today);

  useEffect(() => {
    localStorage.setItem('language', language);
    document.documentElement.lang = locale;
  }, [language, locale]);

  useEffect(() => {
    if (isDisplayMode) localStorage.setItem('displayAutoScroll', String(isScrolling));
  }, [isScrolling]);

  useEffect(() => {
    let active = true;

    fetchReading(language).then(
      (reading) => {
        if (active) setRequest({ language, attempt, reading });
      },
      () => {
        if (active) setRequest({ language, attempt, failed: true });
      }
    );

    return () => { active = false; };
  }, [language, attempt, fetchReading]);

  useAutoRefresh('America/Toronto', retry);

  const hasReading = Boolean(current?.reading);
  useEffect(() => {
    if (isDisplayMode) window.scrollTo(0, 0);
  }, [language, attempt]);

  const failed = Boolean(current?.failed);
  useEffect(() => {
    if (!isDisplayMode || !failed) return undefined;
    const timeout = setTimeout(retry, 30_000);
    return () => clearTimeout(timeout);
  }, [failed, retry]);

  useEffect(() => {
    if (!isDisplayMode || !isScrolling || !hasReading) return undefined;

    let waitUntil = Date.now() + (window.scrollY <= 1 ? 5_000 : 0);
    let reachedBottom = null;
    const interval = setInterval(() => {
      const now = Date.now();
      const maxScroll = document.documentElement.scrollHeight - window.innerHeight;
      if (now < waitUntil || maxScroll <= 1) return;

      if (window.scrollY >= maxScroll - 1) {
        reachedBottom ??= now;
        if (now - reachedBottom >= 8_000) {
          window.scrollTo(0, 0);
          waitUntil = now + 5_000;
          reachedBottom = null;
        }
      } else {
        reachedBottom = null;
        window.scrollBy(0, 1);
      }
    }, 50);
    return () => clearInterval(interval);
  }, [isScrolling, hasReading]);

  useEffect(() => {
    if (!isDisplayMode) return undefined;
    const update = () => setFullscreen(Boolean(document.fullscreenElement));
    document.addEventListener('fullscreenchange', update);
    return () => document.removeEventListener('fullscreenchange', update);
  }, []);

  async function toggleFullscreen() {
    setFullscreenError(false);
    try {
      if (document.fullscreenElement) {
        await document.exitFullscreen();
      } else {
        await document.documentElement.requestFullscreen();
      }
    } catch {
      setFullscreenError(true);
    }
  }

  async function handleSubscription(event) {
    event.preventDefault();
    if (subscription.pending) return;

    const address = email.trim();
    if (!emailPattern.test(address)) {
      setSubscription({
        pending: false,
        error: true,
        message: french ? 'Entrez une adresse courriel valide.' : 'Enter a valid email address.',
      });
      return;
    }

    setSubscription({ pending: true, error: false, message: '' });
    try {
      const message = await subscribe(address);
      setSubscription({ pending: false, error: false, message });
      setEmail('');
    } catch (error) {
      setSubscription({ pending: false, error: true, message: error.message });
    }
  }

  const languageControl = (
    <>
      <label htmlFor="language" className="reader-visually-hidden">{french ? 'Langue' : 'Language'}</label>
      <select id="language" value={language} onChange={(event) => setLanguage(event.target.value)}>
        <option value="English" lang="en">English</option>
        <option value="French" lang="fr">Français</option>
      </select>
    </>
  );

  return (
    <div className={isDisplayMode ? 'reader-display' : undefined}>
      <a className="reader-skip" href="#content">{french ? 'Aller au contenu' : 'Skip to content'}</a>
      <header className="reader-header">
        <div className="reader-width reader-header-inner">
          <a className="reader-brand" href="/">
            <img src={`/design/${icon}`} width="40" height="40" alt="" />
            <span>{name}</span>
          </a>
          {isDisplayMode ? (
            <div className="reader-controls">
              {languageControl}
              <button type="button" data-scrolling={isScrolling} onClick={() => setIsScrolling(!isScrolling)}>
                <span className="reader-switch" aria-hidden="true" />
                {isScrolling
                  ? (french ? 'Suspendre le défilement' : 'Pause auto-scroll')
                  : (french ? 'Reprendre le défilement' : 'Start auto-scroll')}
              </button>
              {document.fullscreenEnabled && (
                <button type="button" onClick={toggleFullscreen}>
                  {fullscreen
                    ? (french ? 'Quitter le plein écran' : 'Exit fullscreen')
                    : (french ? 'Plein écran' : 'Fullscreen')}
                </button>
              )}
              <a href="/" className="reader-control-link">{french ? 'Quitter l’affichage' : 'Exit display'}</a>
            </div>
          ) : (
            <nav aria-label={french ? 'Navigation principale' : 'Main navigation'}>
              <a href={home}>MyDailyReminder</a>
              <a href={sister.url}>{sister.name}</a>
            </nav>
          )}
        </div>
        {fullscreenError && (
          <p role="status" className="reader-width reader-fullscreen-message">
            {french ? 'Le plein écran est indisponible dans ce navigateur.' : 'Fullscreen is unavailable in this browser.'}
          </p>
        )}
      </header>
      <main className="reader-width reader-main" id="content" tabIndex="-1">
        <section className="reader-intro" aria-labelledby="reading-title">
          <div>
            <p className="reader-date">
              <span>{date}</span>
              <span>
                {hijriDate.format('iD')} <bdi lang="ar">{hijriDate.format('iMMMM')}</bdi> {hijriDate.format('iYYYY')} AH
              </span>
            </p>
            <h1 id="reading-title">{title[locale]}</h1>
          </div>
          {!isDisplayMode && (
            <div className="reader-controls">
              {languageControl}
              <a href="?display=1" className="reader-control-link">
                {french ? 'Affichage pour mosquées' : 'Mosque display'}
              </a>
            </div>
          )}
        </section>

        {failed ? (
          <section className="reader-card reader-status">
            <p role="alert">
              {french ? 'La lecture du jour est temporairement indisponible.' : 'Today’s reading is temporarily unavailable.'}
            </p>
            <button type="button" onClick={retry}>{french ? 'Réessayer' : 'Try again'}</button>
          </section>
        ) : hasReading ? (
          children(current.reading, french)
        ) : (
          <p className="reader-card reader-status" role="status">
            {french ? 'Chargement de la lecture du jour…' : 'Loading today’s reading…'}
          </p>
        )}

        {!isDisplayMode && <section className="reader-subscribe" aria-labelledby="subscription-title">
          <div>
            <h2 id="subscription-title">{emailTitle[locale]}</h2>
            <p>{french ? 'Recevez la lecture du jour dans votre boîte courriel.' : 'Get the daily reading in your inbox.'}</p>
          </div>
          <form onSubmit={handleSubscription}>
            <div className="reader-form-fields">
              <label htmlFor="subscription-email" className="reader-visually-hidden">
                {french ? 'Adresse courriel' : 'Email address'}
              </label>
              <input
                id="subscription-email"
                type="email"
                autoComplete="email"
                placeholder={french ? 'Votre adresse courriel' : 'Your email address'}
                value={email}
                onChange={(event) => setEmail(event.target.value)}
                required
              />
              <button type="submit" disabled={subscription.pending}>
                {french ? 'S’abonner' : 'Subscribe'}
              </button>
            </div>
            <p className={subscription.error ? 'reader-form-error' : 'reader-form-message'} role="status">
              {subscription.message}
            </p>
          </form>
        </section>}
      </main>

      {!isDisplayMode && <footer className="reader-footer">
        <div className="reader-width reader-footer-inner">
          <p>&copy; {new Date().getFullYear()} {name}</p>
          <nav aria-label={french ? 'Pied de page' : 'Footer'}>
            <a href={source.url}>{source.name}</a>
            <a href={support}>{french ? 'Assistance' : 'Support'}</a>
          </nav>
        </div>
      </footer>}
    </div>
  );
}
