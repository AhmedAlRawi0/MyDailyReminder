import React from "react";
import { Link } from "react-router-dom";

export default function About() {
  return (
    <section id="journey" className="site-width site-section journey" aria-labelledby="journey-title">
      <img
        src="/design/mosque.webp"
        alt="Ornate mosque dome with arched stained-glass windows"
        width="1200"
        height="800"
        loading="lazy"
      />
      <div className="journey-copy">
        <h2 id="journey-title">How it started</h2>
        <p>
          MyDailyReminder grew out of a daily hadith display for a university
          Muslim Student Association. We wanted to make the original text,
          translation and source easy to read together.
        </p>
        <Link className="text-link" to="/about">
          About MyDailyReminder <span aria-hidden="true">→</span>
        </Link>
      </div>
    </section>
  );
}
