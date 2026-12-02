import React from 'react';

export default function ArabicHadith({ hadeeth }) {
  return (
    <section className="reader-pane reader-pane-arabic" lang="ar" dir="rtl" aria-labelledby="hadith-arabic">
      <h2 id="hadith-arabic">الحديث</h2>
      <blockquote>{hadeeth.hadeeth_ar}</blockquote>
      <p className="reader-attribution">
        {hadeeth.attribution_ar} <span>{hadeeth.grade_ar}</span>
      </p>
    </section>
  );
}

export function ArabicHadithDetails({ hadeeth }) {
  return (
    <div className="reader-pane reader-pane-arabic" lang="ar" dir="rtl">
      {hadeeth.explanation_ar && (
        <section className="reader-detail">
          <h3>الشرح</h3>
          <p>{hadeeth.explanation_ar}</p>
        </section>
      )}
      {hadeeth.hints_ar?.length > 0 && (
        <section className="reader-detail">
          <h3>الفوائد</h3>
          <ul>{hadeeth.hints_ar.map((hint, index) => <li key={index}>{hint}</li>)}</ul>
        </section>
      )}
      {hadeeth.words_meanings_ar?.length > 0 && (
        <section className="reader-detail">
          <h3>معاني الكلمات</h3>
          <dl>
            {hadeeth.words_meanings_ar.map(({ word, meaning }, index) => (
              <div key={index}>
                <dt>{word}</dt>
                <dd>{meaning}</dd>
              </div>
            ))}
          </dl>
        </section>
      )}
      {hadeeth.reference && (
        <section className="reader-detail">
          <h3>المصدر</h3>
          <p>{hadeeth.reference}</p>
        </section>
      )}
    </div>
  );
}
