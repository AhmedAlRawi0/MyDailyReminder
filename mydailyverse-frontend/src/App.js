import React, { useState } from 'react';
import Reader, { savedLanguage } from './components/Reader';
import surahNames from './data/surah_names.json';
import { fetchVerse, subscribeToEmails } from './utils/api';

export default function App() {
  const [language, setLanguage] = useState(savedLanguage);

  return (
    <Reader
      name="MyDailyVerse"
      icon="verse-icon.png"
      title={{ en: 'Verse of the day', fr: 'Verset du jour' }}
      emailTitle={{ en: 'Daily verse by email', fr: 'Le verset du jour par courriel' }}
      sister={{ name: 'MyDailyHadith', url: 'https://hadith.mydailyreminder.ca' }}
      source={{ name: 'QuranEnc', url: 'https://quranenc.com/en/home' }}
      support="https://mydailyreminder.ca/#connect"
      language={language}
      setLanguage={setLanguage}
      fetchReading={fetchVerse}
      subscribe={subscribeToEmails}
    >
      {({ result }, french) => {
        const surah = surahNames[result.sura];
        return (
          <article className="reader-card" aria-labelledby="reading-title">
            <div className="reader-card-meta">
              <span>{surah?.english} <bdi>{result.sura}:{result.aya}</bdi></span>
              <a href="https://quranenc.com/en/home">QuranEnc <span aria-hidden="true">↗</span></a>
            </div>
            <div className="reader-columns">
              <section className="reader-pane reader-pane-arabic" lang="ar" dir="rtl" aria-labelledby="verse-arabic">
                <h2 id="verse-arabic">الآية</h2>
                <blockquote>{result.arabic_text}</blockquote>
                <p className="reader-attribution">
                  {surah?.arabic} <bdi>{result.sura}:{result.aya}</bdi>
                </p>
              </section>
              <section className="reader-pane" aria-labelledby="verse-translation">
                <h2 id="verse-translation">{french ? 'Traduction française' : 'English translation'}</h2>
                <blockquote>{result.translation}</blockquote>
                {result.footnotes?.trim() && (
                  <section className="reader-detail">
                    <h3>{french ? 'Notes' : 'Footnotes'}</h3>
                    <p>{result.footnotes}</p>
                  </section>
                )}
              </section>
            </div>
          </article>
        );
      }}
    </Reader>
  );
}
