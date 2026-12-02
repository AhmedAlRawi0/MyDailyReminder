import React from 'react';

export default function NonArabicHadith({ hadeeth, french }) {
  return (
    <section className="reader-pane" aria-labelledby="hadith-translation">
      <h2 id="hadith-translation">{french ? 'Traduction française' : 'English translation'}</h2>
      <blockquote>{hadeeth.hadeeth}</blockquote>
      <p className="reader-attribution">
        {hadeeth.attribution} <span>{hadeeth.grade}</span>
      </p>
    </section>
  );
}

export function HadithTranslationDetails({ hadeeth, french }) {
  return (
    <div className="reader-pane">
      {hadeeth.explanation && (
        <section className="reader-detail">
          <h3>{french ? 'Explication' : 'Explanation'}</h3>
          <p>{hadeeth.explanation}</p>
        </section>
      )}
      {hadeeth.hints?.length > 0 && (
        <section className="reader-detail">
          <h3>{french ? 'Enseignements' : 'Lessons'}</h3>
          <ul>{hadeeth.hints.map((hint, index) => <li key={index}>{hint}</li>)}</ul>
        </section>
      )}
    </div>
  );
}
