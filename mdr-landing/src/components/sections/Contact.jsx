import React from "react";
import { Link } from "react-router-dom";

export default function Contact() {
  return (
    <section id="connect" className="site-width contact-section" aria-labelledby="contact-title">
      <h2 id="contact-title">Questions or feedback?</h2>
      <div className="actions">
        <Link className="text-link" to="/support">MyDailyHadith support</Link>
        <a className="text-link" href="mailto:mydailyreminder24@gmail.com">Email the team</a>
      </div>
    </section>
  );
}
