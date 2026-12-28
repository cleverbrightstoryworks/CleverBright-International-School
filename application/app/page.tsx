import Link from "next/link";

const asset = (name: string) =>
  `https://raw.githubusercontent.com/cleverbrightstoryworks/CleverBright-International-School/build/nextjs-foundation/assets/${name}`;

const divisions = [
  {
    number: "01",
    title: "Nursery",
    detail: "A considered foundation for early learning, care and discovery.",
    image: "school-campus.webp",
    alt: "School campus and learning environment",
  },
  {
    number: "02",
    title: "Primary",
    detail: "A connected environment for foundational learning and progress.",
    image: "school-hallway.webp",
    alt: "Bright school interior and corridor",
  },
  {
    number: "03",
    title: "Secondary",
    detail: "A structured pathway for academic development and preparation.",
    image: "school-hero.webp",
    alt: "School learning environment",
  },
];

const capabilities = [
  {
    number: "01",
    title: "Admissions & enrolment",
    description:
      "Bring enquiries, applicant review and enrolment into a clearer administrative journey.",
    outcome: "A more coordinated admissions process",
    href: "/redeem",
  },
  {
    number: "02",
    title: "Student information",
    description:
      "Keep student profiles, guardian relationships and enrolment records organised.",
    outcome: "A more dependable student record",
    href: "/redeem",
  },
  {
    number: "03",
    title: "Academic administration",
    description:
      "Bring classes, subjects, attendance, assessments and results into the wider school picture.",
    outcome: "A clearer view of academic activity",
    href: "/redeem",
  },
  {
    number: "04",
    title: "Fees & finance",
    description:
      "Create a more structured approach to fee schedules, invoices and payment records.",
    outcome: "Better organised financial administration",
    href: "/redeem",
  },
  {
    number: "05",
    title: "People & permissions",
    description:
      "Give staff and school communities access that reflects their responsibilities.",
    outcome: "Clearer roles and accountability",
    href: "/redeem",
  },
  {
    number: "06",
    title: "School communications",
    description:
      "Support more consistent, role-appropriate communication across the institution.",
    outcome: "A more connected school community",
    href: "/redeem",
  },
];

const principles = [
  {
    number: "01",
    title: "One institutional view",
    text: "Bring important school operations into a coordinated environment instead of leaving information scattered across disconnected processes.",
  },
  {
    number: "02",
    title: "Structure across divisions",
    text: "Support Nursery, Primary and Secondary within one administrative structure, with responsibilities organised at the appropriate level.",
  },
  {
    number: "03",
    title: "Room to grow",
    text: "Support multiple campuses under central governance while keeping campus-level responsibilities appropriately scoped.",
  },
];

export default function HomePage() {
  return (
    <main className="shell">
      <header className="topbar">
        <Link className="brand" href="/" aria-label="CleverBright International School home">
          <span className="brand-mark">CB</span>
          <span><strong>CLEVERBRIGHT</strong><small>INTERNATIONAL SCHOOL</small></span>
        </Link>
        <div className="topbar-actions">
          <span className="environment">INSTITUTIONAL PLATFORM</span>
          <Link className="login-link" href="/redeem">Explore the platform <span aria-hidden="true">↗</span></Link>
          <Link className="login-link" href="/login">Portal sign in <span aria-hidden="true">↗</span></Link>
        </div>
      </header>

      <section className="hero">
        <p className="eyebrow">SCHOOL MANAGEMENT PLATFORM</p>
        <h1>One school.<br /><em>Connected operations.</em></h1>
        <p className="intro">A central platform for school leadership, teachers, families and students — designed around clear responsibilities and protected access to information.</p>
        <div className="hero-meta"><span><i className="status-dot" /> A connected institutional environment</span><span>Nursery · Primary · Secondary</span></div>
      </section>

      <section className="divisions" aria-labelledby="divisions-title">
        <div className="section-heading">
          <div><p className="eyebrow">A COORDINATED SCHOOL STRUCTURE</p><h2 id="divisions-title">Three divisions. One administration.</h2></div>
          <p>Bring each stage of learning into one institutional structure, with shared oversight and responsibilities that can be organised around each division and campus.</p>
        </div>
        <div className="division-grid division-image-grid">
          {divisions.map((division) => (
            <article className="division-card division-image-card" key={division.number}>
              <div className="division-image-wrap">
                <img src={asset(division.image)} alt={division.alt} loading="lazy" />
                <span>{division.number}</span>
              </div>
              <div className="division-image-copy">
                <h3>{division.title}</h3>
                <p>{division.detail}</p>
              </div>
            </article>
          ))}
        </div>
      </section>

      <section className="institution-section" aria-labelledby="institution-title">
        <div className="institution-copy">
          <p className="eyebrow">BEYOND INDIVIDUAL TASKS</p>
          <h2 id="institution-title">A school is more than the sum of its departments.</h2>
          <p>Admissions affects student records. Student records inform academic administration. Finance, people and communication all contribute to how smoothly the institution operates.</p>
          <p>When these responsibilities are connected, leadership gains a clearer picture of the institution and teams can work with better context.</p>
          <Link className="text-link" href="/redeem">Discover the connected experience <span aria-hidden="true">↗</span></Link>
        </div>
        <div className="institution-visual">
          <img src={asset("school-campus.webp")} alt="School campus environment" loading="lazy" />
          <div className="institution-note"><span>THE BIGGER PICTURE</span><strong>Connected information.<br />Clearer decisions.</strong></div>
        </div>
      </section>

      <section className="modules value-modules" aria-labelledby="modules-title">
        <div className="section-heading">
          <div><p className="eyebrow">THE INSTITUTIONAL ECOSYSTEM</p><h2 id="modules-title">The operations that keep a school moving.</h2></div>
          <p>Explore how essential administrative responsibilities can work together within one connected environment.</p>
        </div>
        <div className="module-grid">
          {capabilities.map((item) => (
            <article className="module-card value-module-card" key={item.number}>
              <div className="module-topline"><span>{item.number}</span><span className="module-arrow" aria-hidden="true">↗</span></div>
              <h3>{item.title}</h3>
              <p>{item.description}</p>
              <div className="module-outcome"><span>INSTITUTIONAL VALUE</span><strong>{item.outcome}</strong></div>
            </article>
          ))}
        </div>
      </section>

      <section className="governance-section" aria-labelledby="governance-title">
        <div className="governance-heading">
          <p className="eyebrow">BUILT AROUND HOW SCHOOLS OPERATE</p>
          <h2 id="governance-title">Central oversight.<br /><em>Thoughtful control.</em></h2>
          <p>Whether an institution operates from one location or across multiple campuses, its information and responsibilities need a clear structure.</p>
        </div>
        <div className="principle-list">
          {principles.map((item) => (
            <article className="principle-row" key={item.number}>
              <span>{item.number}</span><div><h3>{item.title}</h3><p>{item.text}</p></div>
            </article>
          ))}
        </div>
      </section>

      <section className="closing-section">
        <p className="eyebrow">SEE THE INSTITUTIONAL EXPERIENCE</p>
        <h2>Understand what connected operations can make possible.</h2>
        <p>Explore the platform and see how its different areas contribute to a more coordinated school environment.</p>
        <Link className="closing-cta" href="/redeem">Explore the platform <span aria-hidden="true">↗</span></Link>
      </section>

      <footer className="footer">
        <span>© {new Date().getFullYear()} CleverBright International School</span>
        <span>Developed by CleverBright StoryWorks</span>
      </footer>
    </main>
  );
}
