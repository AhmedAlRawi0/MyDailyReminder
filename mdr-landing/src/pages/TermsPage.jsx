import React from "react";
import SitePage from "../components/layout/SitePage";

export default function TermsPage() {
  return (
    <SitePage title="Terms and conditions">
      <section>
        <h2>
          Non-Commercial Use
        </h2>
        <div>
          <p>
            This platform is for educational and non-commercial purposes
            only. Any form of monetization or commercial usage requires
            explicit permission.
          </p>
        </div>
      </section>

      <section>
        <h2>
          Authenticity of Content
        </h2>
        <div>
          <p>
            All content is directly sourced from{" "}
            <a
              href="https://hadeethenc.com/en/home"

              target="_blank"
              rel="noopener noreferrer"
            >
              HadeethEnc
            </a>{" "}
            and{" "}
            <a
              href="https://quranenc.com/en/home"

              target="_blank"
              rel="noopener noreferrer"
            >
              QuraanEnc
            </a>
            . While we ensure that the sources are authentic, we cannot
            take responsibility for the interpretations or understandings
            of individual users.
          </p>
        </div>
      </section>

      <section>
        <h2>
          No Alteration of Content
        </h2>
        <div>
          <p>
            Users are not permitted to alter, modify, or misrepresent the
            content displayed on this platform.
          </p>
        </div>
      </section>

      <section>
        <h2>
          How to Use
        </h2>
        <div>
          <ul>
            <li>
              <strong>Display:</strong>{" "}
              Use the website on digital screens in your mosque, MSA, or
              community center.
            </li>
            <li>
              <strong>Advertise:</strong>{" "}
              Share the link on your social media platforms to engage your
              community.
            </li>
            <li>
              <strong>Learn Daily:</strong>{" "}
              Visit the platform daily to gain knowledge and insight into
              the Sunnah and Quran.
            </li>
          </ul>
        </div>
      </section>

      <section>
        <h2>
          Feedback & Suggestions
        </h2>
        <div>
          <p>
            We value your feedback! If you have suggestions or require
            technical assistance, please{" "}
            <a
              href="mailto:mydailyreminder24@gmail.com"

            >
              contact us
            </a>
            . Your input helps us improve and serve the Ummah better iA.
          </p>
        </div>
      </section>
    </SitePage>
  );
}
