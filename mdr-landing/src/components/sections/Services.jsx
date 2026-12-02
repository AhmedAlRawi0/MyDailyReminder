import React from "react";
import { Link } from "react-router-dom";

const readers = [
  {
    title: "MyDailyHadith",
    icon: "/design/hadith-icon.png",
    description: "Read today’s hadith with its Arabic text, translation, explanation and source.",
    url: "https://hadith.mydailyreminder.ca",
    action: "Open hadith reader",
  },
  {
    title: "MyDailyVerse",
    icon: "/design/reminder-icon.png",
    description: "Read a Qur’an verse in Arabic with its translation and verse number.",
    url: "https://verse.mydailyreminder.ca",
    action: "Open verse reader",
  },
];

export default function Services() {
  return (
    <section id="services" className="site-width site-section" aria-labelledby="read-title">
      <header className="section-heading">
        <h2 id="read-title">Read the daily reminders</h2>
      </header>
      <div className="service-grid">
        {readers.map(({ title, icon, description, url, action }) => (
          <article className="service-card" key={title}>
            <img src={icon} alt="" width="52" height="52" loading="lazy" />
            <div className="service-copy">
              <h3>{title}</h3>
              <p>{description}</p>
              <a href={url}>{action} <span aria-hidden="true">↗</span></a>
            </div>
          </article>
        ))}
      </div>
      <div className="app-strip">
        <div>
          <h3>MyDailyHadith mobile app</h3>
          <p>Read the collection offline, save hadiths, and set a daily reminder.</p>
        </div>
        <Link className="button button-secondary" to="/support">App support</Link>
      </div>
    </section>
  );
}
