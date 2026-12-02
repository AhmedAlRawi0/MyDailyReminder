import React, { useState } from "react";
import { Link } from "react-router-dom";

export default function Navbar() {
  const [menuOpen, setMenuOpen] = useState(false);
  const close = () => setMenuOpen(false);

  return (
    <header className="site-header">
      <div className="site-width site-header-inner">
        <Link to="/" className="brand" onClick={close}>
          <img src="/design/reminder-icon.png" alt="" width="40" height="40" />
          <span>MyDaily<span className="brand-accent">Reminder</span></span>
        </Link>
        <button
          className="menu-button button button-secondary"
          type="button"
          aria-expanded={menuOpen}
          aria-controls="site-nav"
          onClick={() => setMenuOpen(!menuOpen)}
        >
          {menuOpen ? "Close menu" : "Menu"}
        </button>
        <nav id="site-nav" aria-label="Main navigation" className={menuOpen ? "site-nav is-open" : "site-nav"}>
          <Link to="/#services" onClick={close}>Read</Link>
          <Link to="/#uses" onClick={close}>Displays</Link>
          <Link to="/about" onClick={close}>About</Link>
          <Link to="/support" onClick={close}>Support</Link>
          <Link to="/#subscribe" className="button button-secondary" onClick={close}>Get daily emails</Link>
        </nav>
      </div>
    </header>
  );
}
