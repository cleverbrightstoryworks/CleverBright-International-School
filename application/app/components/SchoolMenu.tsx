"use client";

import { useState } from "react";
import Link from "next/link";
import ThemeToggle from "./ThemeToggle";

export default function SchoolMenu() {
  const [open, setOpen] = useState(false);

  const closeMenu = () => setOpen(false);

  return (
    <div className="school-menu">
      <button
        className="school-menu-trigger"
        type="button"
        aria-label={open ? "Close navigation menu" : "Open navigation menu"}
        aria-expanded={open}
        aria-controls="school-navigation-panel"
        onClick={() => setOpen((current) => !current)}
      >
        <span className={open ? "school-menu-icon is-open" : "school-menu-icon"} aria-hidden="true">
          <span />
          <span />
          <span />
        </span>
        <span>{open ? "Close" : "Menu"}</span>
      </button>

      {open && (
        <nav className="school-menu-panel" id="school-navigation-panel" aria-label="Main navigation">
          <p className="school-menu-kicker">EXPLORE THE SCHOOL</p>
          <Link href="#divisions" onClick={closeMenu}>Divisions <span>↗</span></Link>
          <Link href="#institution" onClick={closeMenu}>How it works <span>↗</span></Link>
          <Link href="#capabilities" onClick={closeMenu}>Capabilities <span>↗</span></Link>
          <Link href="#gallery" onClick={closeMenu}>Gallery <span>↗</span></Link>
          <Link href="#parent-faq" onClick={closeMenu}>Parent FAQ <span>↗</span></Link>
          <div className="school-menu-utilities">
            <ThemeToggle />
            <Link className="school-menu-explore" href="/redeem" onClick={closeMenu}>Explore platform <span>↗</span></Link>
            <Link className="school-platform-login" href="/login" onClick={closeMenu}>Portal sign in <span>↗</span></Link>
          </div>
        </nav>
      )}
    </div>
  );
}
