import React, { useState } from "react";

export default function Subscribe() {
  const [email, setEmail] = useState("");
  const [status, setStatus] = useState(null);
  const [isLoading, setIsLoading] = useState(false);

  async function handleSubmit(event) {
    event.preventDefault();
    if (isLoading) return;
    setIsLoading(true);
    setStatus(null);
    try {
      const response = await fetch("https://mydailyhadith.onrender.com/subscribe", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email: email.trim() }),
      });

      if (response.ok) {
        setStatus({ message: "You’re subscribed. Look for your daily reminder in your inbox." });
        setEmail("");
      } else {
        setStatus({ error: true, message: "We couldn’t subscribe you. Please try again." });
      }
    } catch {
      setStatus({ error: true, message: "We couldn’t connect. Please try again in a moment." });
    } finally {
      setIsLoading(false);
    }
  }

  return (
    <section id="subscribe" className="site-width site-section" aria-labelledby="subscribe-title">
      <div className="subscribe-panel">
        <div>
          <h2 id="subscribe-title">A reminder in your inbox</h2>
          <p>Receive a free daily hadith and Qur’an verse by email.</p>
        </div>
        <form onSubmit={handleSubmit} className="subscribe-form">
          <label htmlFor="reminder-email">Email address</label>
          <div className="subscribe-fields">
            <input
              id="reminder-email"
              type="email"
              autoComplete="email"
              placeholder="you@example.com"
              value={email}
              onChange={(event) => setEmail(event.target.value)}
              required
            />
            <button type="submit" className="button button-primary" disabled={isLoading}>
              {isLoading ? "Subscribing…" : "Subscribe"}
            </button>
          </div>
          <p aria-live="polite" className={status?.error ? "form-status form-error" : "form-status"}>
            {status?.message}
          </p>
        </form>
      </div>
    </section>
  );
}
