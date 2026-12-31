"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";

type Props = { workspaceId: string };

const items = [
  { key: "", label: "School overview", description: "Workspace home" },
  { key: "admissions", label: "Admissions", description: "Enquiries and applications" },
  { key: "students", label: "Students", description: "Student records" },
  { key: "academics", label: "Academics", description: "Classes and curriculum" },
  { key: "fees", label: "Fees & Finance", description: "Schedules, invoices and payments" },
  { key: "staff", label: "Staff & Roles", description: "Staff directory and responsibilities" },
  { key: "communications", label: "Communications", description: "School notices and messages" },
];

export default function SecureWorkspaceMenu({ workspaceId }: Props) {
  const [open, setOpen] = useState(false);
  const [darkMode, setDarkMode] = useState(false);
  const pathname = usePathname();
  const base = `/demo/${workspaceId}`;

  useEffect(() => {
    try {
      const savedTheme = window.localStorage.getItem("cleverbright-secure-theme");
      const isDark = savedTheme === "dark";
      document.documentElement.dataset.theme = isDark ? "dark" : "light";
      const syncThemeState = window.setTimeout(() => setDarkMode(isDark), 0);
      return () => window.clearTimeout(syncThemeState);
    } catch {
      document.documentElement.dataset.theme = "light";
    }
  }, []);

  function toggleTheme() {
    const nextIsDark = !darkMode;
    setDarkMode(nextIsDark);
    document.documentElement.dataset.theme = nextIsDark ? "dark" : "light";
    try {
      window.localStorage.setItem("cleverbright-secure-theme", nextIsDark ? "dark" : "light");
    } catch {
      // Theme remains active for the current page even when storage is unavailable.
    }
  }

  useEffect(() => {
    if (!open) return;
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === "Escape") setOpen(false);
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [open]);

  useEffect(() => {
    const closeAfterNavigation = window.setTimeout(() => setOpen(false), 0);
    return () => window.clearTimeout(closeAfterNavigation);
  }, [pathname]);

  return (
    <div className="secure-workspace-menu">
      <button
        className="secure-menu-trigger"
        type="button"
        aria-label={open ? "Close school workspace navigation" : "Open school workspace navigation"}
        aria-expanded={open}
        aria-controls="secure-workspace-navigation"
        onClick={() => setOpen((value) => !value)}
      >
        <span className={open ? "secure-menu-icon is-open" : "secure-menu-icon"} aria-hidden="true">
          <span /><span /><span />
        </span>
        <span>{open ? "Close" : "Workspace menu"}</span>
      </button>

      {open && (
        <>
          <button className="secure-menu-backdrop" type="button" aria-label="Close navigation" onClick={() => setOpen(false)} />
          <nav className="secure-menu-drawer" id="secure-workspace-navigation" aria-label="Secure school workspace">
            <div className="secure-menu-heading">
              <span className="secure-menu-kicker">PRIVATE WORKSPACE</span>
              <strong>School navigation</strong>
              <p>Move between the areas available in this school workspace.</p>
            </div>
            <div className="secure-menu-links">
              {items.map((item, index) => {
                const href = item.key ? `${base}/${item.key}` : base;
                const active = item.key ? pathname === href || pathname.startsWith(`${href}/`) : pathname === base;
                return (
                  <Link
                    className={active ? "secure-menu-link is-active" : "secure-menu-link"}
                    href={href}
                    key={item.key || "overview"}
                    aria-current={active ? "page" : undefined}
                    onClick={() => setOpen(false)}
                  >
                    <span className="secure-menu-index">0{index + 1}</span>
                    <span className="secure-menu-link-copy"><strong>{item.label}</strong><small>{item.description}</small></span>
                    <span className="secure-menu-arrow" aria-hidden="true">↗</span>
                  </Link>
                );
              })}
            </div>
            <div className="secure-menu-footer">
              <button
                className="secure-theme-toggle"
                type="button"
                onClick={toggleTheme}
                aria-pressed={darkMode}
              >
                <span aria-hidden="true">{darkMode ? "☀" : "☾"}</span>
                <span>{darkMode ? "Switch to light mode" : "Switch to dark mode"}</span>
                <span className="secure-theme-state">{darkMode ? "ON" : "OFF"}</span>
              </button>
              <Link href="/demo" onClick={() => setOpen(false)}>← All my school workspaces</Link>
              <span>Access remains subject to your assigned role and permissions.</span>
            </div>
          </nav>
        </>
      )}
    </div>
  );
}
