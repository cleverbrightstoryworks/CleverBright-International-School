import Image from "next/image";
import Link from "next/link";
import SchoolMenu from "./components/SchoolMenu";

const asset = (name: string) => {
  const uploadedImages: Record<string, string> = {
    "school-nursery.webp": "https://raw.githubusercontent.com/cleverbrightstoryworks/CleverBright-International-School/main/cleverbright%20nursery%20class%20room.webp",
    "school-primary.webp": "https://raw.githubusercontent.com/cleverbrightstoryworks/CleverBright-International-School/main/cleverbright%20primary%20class.webp",
    "school-secondary.webp": "https://raw.githubusercontent.com/cleverbrightstoryworks/CleverBright-International-School/main/cleverbright%20international%20science%20lap.webp",
  };
  return uploadedImages[name] ?? `https://raw.githubusercontent.com/cleverbrightstoryworks/CleverBright-International-School/build/nextjs-foundation/assets/${name}`;
};

const divisions = [
  { number: "01", title: "Nursery", detail: "A considered foundation for early learning, care and discovery.", image: "school-nursery.webp", alt: "CleverBright nursery classroom" },
  { number: "02", title: "Primary", detail: "A connected environment for foundational learning and progress.", image: "school-primary.webp", alt: "CleverBright primary classroom" },
  { number: "03", title: "Secondary", detail: "A structured pathway for academic development and preparation.", image: "school-secondary.webp", alt: "CleverBright secondary science laboratory" },
];

const capabilities = [
  { number: "01", title: "Admissions & enrolment", description: "Bring enquiries, applicant review and enrolment into a clearer administrative journey.", outcome: "A more coordinated admissions process", href: "/redeem" },
  { number: "02", title: "Student information", description: "Keep student profiles, guardian relationships and enrolment records organised.", outcome: "A more dependable student record", href: "/redeem" },
  { number: "03", title: "Academic administration", description: "Bring classes, subjects, attendance, assessments and results into the wider school picture.", outcome: "A clearer view of academic activity", href: "/redeem" },
  { number: "04", title: "Fees & finance", description: "Create a more structured approach to fee schedules, invoices and payment records.", outcome: "Better organised financial administration", href: "/redeem" },
  { number: "05", title: "People & permissions", description: "Give staff and school communities access that reflects their responsibilities.", outcome: "Clearer roles and accountability", href: "/redeem" },
  { number: "06", title: "School communications", description: "Support more consistent, role-appropriate communication across the institution.", outcome: "A more connected school community", href: "/redeem" },
];

const principles = [
  { number: "01", title: "One institutional view", text: "Bring important school operations into a coordinated environment instead of leaving information scattered across disconnected processes." },
  { number: "02", title: "Structure across divisions", text: "Support Nursery, Primary and Secondary within one administrative structure, with responsibilities organised at the appropriate level." },
  { number: "03", title: "Room to grow", text: "Support multiple campuses under central governance while keeping campus-level responsibilities appropriately scoped." },
];

export default function HomePage() {
  return (
    <main className="shell public-school-home">
      <div className="school-platform-note">A CONNECTED SCHOOL MANAGEMENT EXPERIENCE · BY CLEVERBRIGHT STORYWORKS</div>
      <header className="topbar school-platform-topbar">
        <Link className="brand school-platform-brand" href="/" aria-label="CleverBright International School home">
          <span>CleverBright International School</span>
          <small>Curiosity lives here</small>
        </Link>
        <SchoolMenu />
      </header>

      <section className="school-hero-image" aria-label="CleverBright International School welcome">
        <Image src={asset("school-hero.webp")} alt="CleverBright International School — Your Future Has a Place Here" width={1920} height={1080} priority sizes="100vw" />
        <Link className="school-header-hotspot school-header-admissions" href="/redeem" aria-label="Explore platform access" />
        <Link className="school-header-hotspot school-header-campus" href="#divisions" aria-label="Explore school divisions" />
      </section>
      <div className="school-welcome-ribbon"><span>BIG QUESTIONS</span><i>✦</i><span>BRIGHT IDEAS</span><i>✦</i><span>BOLD POSSIBILITIES</span><i>✦</i><span>ROOM TO GROW</span></div>

      <section className="divisions" id="divisions" aria-labelledby="divisions-title">
        <div className="section-heading">
          <div><p className="eyebrow">A COORDINATED SCHOOL STRUCTURE</p><h2 id="divisions-title">Three divisions. One administration.</h2></div>
          <p>Bring each stage of learning into one institutional structure, with shared oversight and responsibilities that can be organised around each division and campus.</p>
        </div>
        <div className="division-grid division-image-grid">
          {divisions.map((division) => (
            <article className="division-card division-image-card" key={division.number}>
              <div className="division-image-wrap"><Image src={asset(division.image)} alt={division.alt} width={900} height={600} loading="lazy" sizes="(max-width: 700px) 100vw, (max-width: 1100px) 50vw, 33vw" /><span>{division.number}</span></div>
              <div className="division-image-copy"><h3>{division.title}</h3><p>{division.detail}</p></div>
            </article>
          ))}
        </div>
      </section>

      <section className="institution-section" id="institution" aria-labelledby="institution-title">
        <div className="institution-copy">
          <p className="eyebrow">BEYOND INDIVIDUAL TASKS</p>
          <h2 id="institution-title">A school is more than the sum of its departments.</h2>
          <p>Admissions affects student records. Student records inform academic administration. Finance, people and communication all contribute to how smoothly the institution operates.</p>
          <p>When these responsibilities are connected, leadership gains a clearer picture of the institution and teams can work with better context.</p>
          <Link className="text-link" href="/redeem">Discover the connected experience <span aria-hidden="true">↗</span></Link>
        </div>
        <div className="institution-visual">
          <Image src={asset("school-primary.webp")} alt="CleverBright primary classroom" width={1200} height={800} loading="lazy" sizes="(max-width: 900px) 100vw, 50vw" />
          <div className="institution-note"><span>THE BIGGER PICTURE</span><strong>Connected information.<br />Clearer decisions.</strong></div>
        </div>
      </section>

      <section className="modules value-modules" id="capabilities" aria-labelledby="modules-title">
        <div className="section-heading">
          <div><p className="eyebrow">THE INSTITUTIONAL ECOSYSTEM</p><h2 id="modules-title">The operations that keep a school moving.</h2></div>
          <p>Explore how essential administrative responsibilities can work together within one connected environment.</p>
        </div>
        <div className="module-grid">
          {capabilities.map((item) => (
            <article className="module-card value-module-card" key={item.number}>
              <div className="module-topline"><span>{item.number}</span><span className="module-arrow" aria-hidden="true">↗</span></div>
              <h3>{item.title}</h3><p>{item.description}</p>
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
          {principles.map((item) => <article className="principle-row" key={item.number}><span>{item.number}</span><div><h3>{item.title}</h3><p>{item.text}</p></div></article>)}
        </div>
      </section>

      <section className="school-gallery-section" id="gallery" aria-labelledby="gallery-title">
        <div className="section-heading">
          <div><p className="eyebrow">A GLIMPSE OF SCHOOL LIFE</p><h2 id="gallery-title">Spaces to learn, discover and grow.</h2></div>
          <p>A visual introduction to the kinds of learning spaces and experiences families can explore. Images are illustrative and do not claim to show actual school events.</p>
        </div>
        <div className="school-gallery-grid">
          <figure className="school-gallery-item school-gallery-wide"><Image src="https://images.unsplash.com/photo-1509062522246-3755977927d7?auto=format&fit=crop&w=1400&q=85" alt="Bright, welcoming classroom learning space" width={1400} height={900} loading="lazy" sizes="100vw" /><figcaption>Learning spaces</figcaption></figure>
          <figure className="school-gallery-item"><Image src="https://images.unsplash.com/photo-1503676260728-1c00da094a0b?auto=format&fit=crop&w=900&q=85" alt="Students learning together in a classroom" width={900} height={700} loading="lazy" sizes="(max-width: 700px) 100vw, 33vw" /><figcaption>Collaborative learning</figcaption></figure>
          <figure className="school-gallery-item"><Image src="https://images.unsplash.com/photo-1580582932707-520aed937b7b?auto=format&fit=crop&w=900&q=85" alt="Modern school classroom interior" width={900} height={700} loading="lazy" sizes="(max-width: 700px) 100vw, 33vw" /><figcaption>Classroom environment</figcaption></figure>
          <figure className="school-gallery-item"><Image src="https://images.unsplash.com/photo-1560785496-3c9d27877182?auto=format&fit=crop&w=900&q=85" alt="School library and reading area" width={900} height={700} loading="lazy" sizes="(max-width: 700px) 100vw, 33vw" /><figcaption>Reading and discovery</figcaption></figure>
          <figure className="school-gallery-item"><Image src="https://images.unsplash.com/photo-1588072432836-e10032774350?auto=format&fit=crop&w=900&q=85" alt="Learning materials arranged for classroom activities" width={900} height={700} loading="lazy" sizes="(max-width: 700px) 100vw, 33vw" /><figcaption>Hands-on learning</figcaption></figure>
          <figure className="school-gallery-item school-gallery-wide"><Image src="https://images.unsplash.com/photo-1577896851231-70ef18881754?auto=format&fit=crop&w=1400&q=85" alt="Teacher supporting students during a lesson" width={1400} height={900} loading="lazy" sizes="100vw" /><figcaption>Guided learning</figcaption></figure>
        </div>
        <p className="gallery-disclaimer">Illustrative photography. Replace with verified school photographs when available.</p>
      </section>

      <section className="parent-faq-section" id="parent-faq" aria-labelledby="parent-faq-title">
        <div className="section-heading">
          <div><p className="eyebrow">HELPFUL INFORMATION FOR FAMILIES</p><h2 id="parent-faq-title">Questions parents often ask.</h2></div>
          <p>Clear starting points for families considering the school. For details specific to a child&apos;s circumstances, contact the school directly.</p>
        </div>
        <div className="parent-faq-list">
          <details><summary>Which age groups and classes does the school cater for?</summary><p>The school is structured around Nursery, Primary and Secondary divisions. Age placement and class entry requirements should be confirmed with the admissions team.</p></details>
          <details><summary>How do I enquire about admission?</summary><p>Begin with an admissions enquiry through the school&apos;s official contact channel. The admissions team can explain availability, entry requirements, assessments and the documents needed.</p></details>
          <details><summary>Can I visit the school before making a decision?</summary><p>Families should contact the school to ask about arranging a visit, meeting the appropriate staff and learning more about the learning environment.</p></details>
          <details><summary>How can I find out about school fees and payment arrangements?</summary><p>Fee schedules can vary by division, class and school year. Request the current approved fee information directly from the school before making payment.</p></details>
          <details><summary>What documents may be needed for admission?</summary><p>Requirements can depend on the child&apos;s age and previous school history. The admissions team will provide the current checklist, which may include prior academic records and relevant identity or age documentation.</p></details>
          <details><summary>How will parents receive updates about their child?</summary><p>Ask the school which official channels it uses for notices, meetings, progress updates and urgent communication, and how parent or guardian contact details are verified.</p></details>
          <details><summary>What support is available if my child needs additional help?</summary><p>Discuss your child&apos;s learning needs privately with the school so staff can explain the support, referral or accommodation options they can genuinely provide.</p></details>
          <details><summary>How do I know which campus or division is right?</summary><p>The admissions team can help clarify the appropriate division and campus based on the child&apos;s age, class history, availability and the school&apos;s current structure.</p></details>
        </div>
      </section>

      <section className="closing-section">
        <p className="eyebrow">SEE THE INSTITUTIONAL EXPERIENCE</p>
        <h2>Understand what connected operations can make possible.</h2>
        <p>Explore the platform and see how its different areas contribute to a more coordinated school environment.</p>
        <Link className="closing-cta" href="/redeem">Explore the platform <span aria-hidden="true">↗</span></Link>
      </section>

      <footer className="footer"><span>© {new Date().getFullYear()} CleverBright International School</span><span>Developed by CleverBright StoryWorks</span></footer>
    </main>
  );
}
