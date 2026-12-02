import React, { useState } from 'react';
import ArabicHadith, { ArabicHadithDetails } from './components/ArabicHadith';
import NonArabicHadith, { HadithTranslationDetails } from './components/NonArabicHadith';
import Reader, { isDisplayMode, savedLanguage } from './components/Reader';
import useAutoRefresh from './hooks/useAutoRefresh';
import { fetchHadeeth, sendEmail, subscribeToEmails } from './utils/api';

export default function App() {
  const [language, setLanguage] = useState(savedLanguage);
  useAutoRefresh('Australia/Sydney', isDisplayMode ? null : sendEmail);

  return (
    <Reader
      name="MyDailyHadith"
      icon="hadith-icon.png"
      title={{ en: 'Hadith of the day', fr: 'Hadith du jour' }}
      emailTitle={{ en: 'Daily hadith by email', fr: 'Le hadith du jour par courriel' }}
      sister={{ name: 'MyDailyVerse', url: 'https://verse.mydailyreminder.ca' }}
      source={{ name: 'HadeethEnc', url: 'https://hadeethenc.com/en/home' }}
      support="https://mydailyreminder.ca/support"
      language={language}
      setLanguage={setLanguage}
      fetchReading={fetchHadeeth}
      subscribe={subscribeToEmails}
    >
      {(hadeeth, french) => (
        <article className="reader-card" aria-labelledby="reading-title">
          <div className="reader-card-meta">
            <span className="reader-dara" aria-hidden="true" />
            <a href={`https://hadeethenc.com/${french ? 'fr' : 'en'}/browse/hadith/${encodeURIComponent(hadeeth.id)}`}>
              HadeethEnc {hadeeth.id} <span aria-hidden="true">↗</span>
            </a>
          </div>
          <div className="reader-columns">
            <ArabicHadith hadeeth={hadeeth} />
            <NonArabicHadith hadeeth={hadeeth} french={french} />
          </div>
          <div className="reader-columns reader-more">
            <ArabicHadithDetails hadeeth={hadeeth} />
            <HadithTranslationDetails hadeeth={hadeeth} french={french} />
          </div>
        </article>
      )}
    </Reader>
  );
}
