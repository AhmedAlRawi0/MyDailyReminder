import React from "react";
import { Link } from "react-router-dom";

export default function Footer() {
  return (
    <footer className="site-footer">
      <div className="site-width">
        <div className="footer-grid">
          <Link className="brand" to="/">
            <img src="/design/reminder-icon.png" alt="" width="40" height="40" loading="lazy" />
            <span>MyDaily<span className="brand-accent">Reminder</span></span>
          </Link>
          <nav aria-label="Read">
            <h2>Read</h2>
            <a href="https://hadith.mydailyreminder.ca">MyDailyHadith</a>
            <a href="https://verse.mydailyreminder.ca">MyDailyVerse</a>
            <Link to="/#subscribe">Daily emails</Link>
          </nav>
          <nav aria-label="About and help">
            <h2>About and help</h2>
            <Link to="/about">About us</Link>
            <Link to="/support">App support</Link>
            <Link to="/privacy">App privacy policy</Link>
            <Link to="/terms">Terms and conditions</Link>
          </nav>
          <nav aria-label="Get in touch">
            <h2>Get in touch</h2>
            <a href="mailto:mydailyreminder24@gmail.com">Email us</a>
            <a href="https://github.com/AhmedAlRawi0/MyDailyReminder">GitHub</a>
            <a href="https://www.linkedin.com/company/mydailyreminder">LinkedIn</a>
          </nav>
        </div>
        <p className="footer-note">© {new Date().getFullYear()} MyDailyReminder</p>
      </div>
    </footer>
  );
}
