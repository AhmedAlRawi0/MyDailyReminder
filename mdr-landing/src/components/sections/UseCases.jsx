import React from "react";

export default function UseCases() {
  return (
    <section id="uses" className="site-width site-section" aria-labelledby="uses-title">
      <div className="subscribe-panel display-panel">
        <div>
          <h2 id="uses-title">Mosque and community displays</h2>
          <p>
            Open either reader on a shared screen and select Fullscreen. The
            reading updates daily, and auto-scroll gives longer passages room to read.
          </p>
        </div>
        <div className="actions">
          <a className="button button-primary" href="https://hadith.mydailyreminder.ca/?display=1">
            Open hadith display <span aria-hidden="true">↗</span>
          </a>
          <a className="button button-secondary" href="https://verse.mydailyreminder.ca/?display=1">
            Open verse display <span aria-hidden="true">↗</span>
          </a>
        </div>
      </div>
    </section>
  );
}
