const modules = [
  {
    number: "01",
    title: "Admissions",
    description: "Applications, entry requirements, review and enrolment.",
    status: "Planned",
  },
  {
    number: "02",
    title: "Student records",
    description: "Student profiles, guardians, enrolments and class placement.",
    status: "Planned",
  },
  {
    number: "03",
    title: "Academics",
    description: "Classes, subjects, attendance, assessments and results.",
    status: "Planned",
  },
  {
    number: "04",
    title: "Finance",
    description: "Fee schedules, invoices, sibling discounts and payment records.",
    status: "Planned",
  },
  {
    number: "05",
    title: "People & access",
    description: "Staff, parents, students, roles and scoped permissions.",
    status: "Planned",
  },
  {
    number: "06",
    title: "School communications",
    description: "Announcements and role-appropriate school updates.",
    status: "Planned",
  },
];

export default function HomePage() {
  return (
    <main className="shell">
      <header className="topbar">
        <a className="brand" href="/" aria-label="CleverBright International School home">
          <span className="brand-mark">CB</span>
          <span>
            <strong>CLEVERBRIGHT</strong>
            <small>INTERNATIONAL SCHOOL</small>
          </span>
        </a>
        <span className="environment">APPLICATION FOUNDATION</span>
      </header>

      <section className="hero">
        <p className="eyebrow">SCHOOL MANAGEMENT PLATFORM</p>
        <h1>One school.<br /><em>Connected operations.</em></h1>
        <p className="intro">
          A central platform for school leadership, teachers, families and
          students — designed around clear responsibilities and protected
          access to information.
        </p>
        <div className="hero-meta">
          <span><i className="status-dot" /> Foundation workspace</span>
          <span>Nursery · Primary · Secondary</span>
        </div>
      </section>

      <section className="divisions" aria-labelledby="divisions-title">
        <div className="section-heading">
          <div>
            <p className="eyebrow">ACADEMIC STRUCTURE</p>
            <h2 id="divisions-title">Three divisions. One administration.</h2>
          </div>
          <p>Shared governance with permissions scoped to each division and, where configured, each physical campus.</p>
        </div>
        <div className="division-grid">
          <article className="division-card"><span>01</span><h3>Nursery</h3><p>Early years foundation</p></article>
          <article className="division-card"><span>02</span><h3>Primary</h3><p>Basic education</p></article>
          <article className="division-card"><span>03</span><h3>Secondary</h3><p>Secondary education</p></article>
        </div>
      </section>

      <section className="modules" aria-labelledby="modules-title">
        <div className="section-heading">
          <div>
            <p className="eyebrow">PLATFORM ROADMAP</p>
            <h2 id="modules-title">Core school operations</h2>
          </div>
          <span className="roadmap-count">06 MODULES</span>
        </div>
        <div className="module-grid">
          {modules.map((module) => (
            <article className="module-card" key={module.number}>
              <div className="module-topline"><span>{module.number}</span><span className="module-status">{module.status}</span></div>
              <h3>{module.title}</h3>
              <p>{module.description}</p>
            </article>
          ))}
        </div>
      </section>

      <aside className="notice">
        <strong>Development environment</strong>
        <p>
          This screen is the application foundation, not a live school portal.
          Authentication, database operations and role-specific workspaces
          will be enabled only after the backend and security policies are
          configured and tested.
        </p>
      </aside>

      <footer className="footer">
        <span>© {new Date().getFullYear()} CleverBright International School</span>
        <span>Developed by CleverBright StoryWorks</span>
      </footer>
    </main>
  );
}
