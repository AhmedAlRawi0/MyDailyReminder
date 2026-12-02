import React from "react";

export default function Features() {
  return (
    <section id="features" className="site-width site-section" aria-labelledby="features-title">
      <h2 id="features-title" className="section-heading">What’s included</h2>
      <div className="text-grid">
        <article>
          <h3>Read in your language</h3>
          <p>Read the original Arabic alongside an English or French translation.</p>
        </article>
        <article>
          <h3>Find the source</h3>
          <p>Each hadith includes its attribution and grade. Each verse includes its surah and verse number.</p>
        </article>
        <article>
          <h3>Display the daily reading</h3>
          <p>Use <a href="#uses">mosque display mode</a> for larger text, fullscreen and auto-scroll.</p>
        </article>
      </div>
    </section>
  );
}
