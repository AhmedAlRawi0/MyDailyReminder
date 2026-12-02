import React, { useEffect } from "react";
import { Link } from "react-router-dom";

export default function SitePage({ title, children }) {
  useEffect(() => {
    const previousTitle = document.title;
    document.title = title;
    return () => { document.title = previousTitle; };
  }, [title]);

  return (
    <main id="content" className="site-width document-page" tabIndex={-1}>
      <Link className="back-link" to="/"><span aria-hidden="true">←</span> Back to home</Link>
      <article className="document-card">
        <h1>{title}</h1>
        <div className="document-copy">{children}</div>
      </article>
    </main>
  );
}
