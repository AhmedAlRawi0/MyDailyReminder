import React from "react";
import { Link } from "react-router-dom";
import SitePage from "../components/layout/SitePage";

export default function AboutPage() {
  return (
    <SitePage title="About MyDailyReminder">
      <p>
        MyDailyReminder began in December 2024 as a daily hadith display for a
        university Muslim Student Association. It grew into a free resource for
        reading Qur’an verses and hadiths alongside their translations and sources.
      </p>
      <section>
        <h2>Daily readers</h2>
        <p>
          <a href="https://hadith.mydailyreminder.ca">MyDailyHadith</a> includes
          the Arabic text, translation, explanation, benefits and source.{" "}
          <a href="https://verse.mydailyreminder.ca">MyDailyVerse</a> pairs each
          verse with a translation and reference. Use <Link to="/#uses">mosque
          display mode</Link> for fullscreen reading on shared displays.
        </p>
      </section>
      <section>
        <h2>Sources</h2>
        <p>
          Our hadith content comes from{" "}
          <a href="https://hadeethenc.com/en/home">HadeethEnc</a>. Qur’an
          translations come from <a href="https://quranenc.com/en/home">QuranEnc</a>.
        </p>
      </section>
      <section>
        <h2>Get involved</h2>
        <p>
          You can contribute through{" "}
          <a href="https://github.com/AhmedAlRawi0/MyDailyReminder">GitHub</a>,
          follow the project on{" "}
          <a href="https://www.linkedin.com/company/mydailyreminder">LinkedIn</a>,
          or <Link to="/support">contact us for support</Link>.
        </p>
      </section>
    </SitePage>
  );
}
