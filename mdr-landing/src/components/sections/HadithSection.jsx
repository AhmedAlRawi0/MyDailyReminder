import React from "react";
import hadith from "../../data/featuredHadith.json";

const { ar, en } = hadith;
const removeOuterBrackets = (text) => text.replace(/^\[(.*)\]$/, "$1");

export default function HadithDisplay() {
  return (
    <article className="featured-hadith" aria-labelledby="featured-title">
      <header className="featured-header">
        <span className="dara" aria-hidden="true" />
        <h2 id="featured-title">From the hadith collection</h2>
      </header>
      <blockquote className="hadith-quote">
        <p className="hadith-arabic" lang="ar" dir="rtl">{ar.text}</p>
        <p className="hadith-translation" lang="en">{en.text}</p>
      </blockquote>
      <div className="hadith-source">
        <span className="grade">{removeOuterBrackets(en.grade)}</span>
        <span>{removeOuterBrackets(en.source)}</span>
      </div>
      <a className="source-link" href={en.link}>
        HadeethEnc · {hadith.id} <span aria-hidden="true">↗</span>
      </a>
    </article>
  );
}
