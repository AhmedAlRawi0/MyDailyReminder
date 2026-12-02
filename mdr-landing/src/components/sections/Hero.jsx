import React from "react";
import HadithDisplay from "./HadithSection";

export default function Hero() {
  return (
    <section className="site-width hero" aria-labelledby="home-title">
      <div className="hero-copy">
        <h1 id="home-title">A daily reminder, <span>at your pace.</span></h1>
        <p>
          Read a verse from the Qur’an or a hadith with its translation and
          source. A moment to reflect, wherever you are.
        </p>
        <div className="actions">
          <a className="button button-primary" href="https://hadith.mydailyreminder.ca">
            Read today’s hadith <span aria-hidden="true">↗</span>
          </a>
          <a className="button button-secondary" href="https://verse.mydailyreminder.ca">
            Read today’s verse <span aria-hidden="true">↗</span>
          </a>
        </div>
        <p className="hero-languages">Arabic, English and French</p>
      </div>
      <HadithDisplay />
    </section>
  );
}
