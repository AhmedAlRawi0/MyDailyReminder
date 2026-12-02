import React from "react";
import { Link } from "react-router-dom";
import SitePage from "../components/layout/SitePage";

const supportEmail = "mydailyreminder24@gmail.com";

export function PrivacyPage() {
  return (
    <SitePage title="MyDailyHadith Privacy Policy">
      <p>
        MyDailyHadith is published by Buildnest in collaboration with the
        MyDailyReminder team. The app works offline and does not collect or
        share personal data. There are no accounts, ads, analytics, or crash
        reporting.
      </p>
      <p>
        Your saved hadiths, folders, notes, and reminder settings stay on your
        device. You can delete them by clearing the app&apos;s storage or
        uninstalling it. When you share a hadith, your notes stay private.
      </p>
      <p>
        Links and shares are handled by your browser or the app you choose. If
        you email us, we use your message to reply. For privacy questions,
        contact{" "}
        <a href={`mailto:${supportEmail}`}>
          {supportEmail}
        </a>
        .
      </p>
    </SitePage>
  );
}

export function SupportPage() {
  return (
    <SitePage title="MyDailyHadith Support">
      <p>
        Have a question about MyDailyHadith or want to share feedback? Email{" "}
        <a href={`mailto:${supportEmail}?subject=MyDailyHadith%20support`}>
          {supportEmail}
        </a>
        .
      </p>
      <p>
        If you&apos;re reporting an issue, tell us what happened and include
        your device model and app version.
      </p>
      <p>
        <Link to="/privacy">Privacy policy</Link>
      </p>
    </SitePage>
  );
}
