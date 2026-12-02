import React from "react";
import About from "../components/sections/About";
import Contact from "../components/sections/Contact";
import Features from "../components/sections/Features";
import Hero from "../components/sections/Hero";
import Partners from "../components/sections/Partners";
import Services from "../components/sections/Services";
import Subscribe from "../components/sections/Subscribe";
import UseCases from "../components/sections/UseCases";

export default function LandingPage() {
  return (
    <main id="content" tabIndex={-1}>
      <Hero />
      <Services />
      <Subscribe />
      <About />
      <Features />
      <UseCases />
      <Partners />
      <Contact />
    </main>
  );
}
