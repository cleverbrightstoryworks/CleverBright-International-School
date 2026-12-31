import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

type DemoWorkspace = {
  workspace_id: string;
  institution_name: string;
  display_label: string;
  demo_role: string;
  expires_at: string;
  divisions: string[];
  campuses: string[];
};
type PageProps = { params: Promise<{ workspaceId: string }> };

const modules = [
  { key: "dashboard", title: "School overview", description: "A central view of school operations, activity and important notices." },
  { key: "admissions", title: "Admissions", description: "Manage enquiries, applications, reviews and admission decisions." },
  { key: "students", title: "Students", description: "Organise student records, guardians, class placement and history." },
  { key: "academics", title: "Academics", description: "Coordinate classes, subjects, timetables, attendance and results." },
  { key: "fees", title: "Fees & finance", description: "Configure fee schedules, track balances and review payment records." },
  { key: "staff", title: "Staff & roles", description: "Manage staff profiles, responsibilities and campus-level permissions." },
  { key: "communications", title: "Communications", description: "Coordinate school announcements and family communication." },
];

export default async function DemoWorkspacePage({ params }: PageProps) {
  const { workspaceId } = await params;
  const supabase = await createClient();
  const { data } = await supabase.rpc("get_my_demo_workspaces");
  const workspace = ((data ?? []) as DemoWorkspace[]).find((item) => item.workspace_id === workspaceId);
  if (!workspace) notFound();

  return (
    <section className="workspace-content demo-home">
      <div className="demo-welcome">
        <div><p className="eyebrow">SCHOOL OPERATIONS</p><h1>{workspace.institution_name}</h1><p className="workspace-lead">Welcome, {workspace.display_label}. Your private school workspace is ready for review.</p></div>
        <span className="demo-role-pill">{workspace.demo_role.replaceAll("_", " ")}</span>
      </div>
      <div className="demo-overview-strip">
        <div><span>CAMPUSES</span><strong>{workspace.campuses.length}</strong></div>
        <div><span>DIVISIONS</span><strong>{workspace.divisions.length}</strong></div>
        <div><span>ACCESS UNTIL</span><strong>{new Date(workspace.expires_at).toLocaleDateString("en-NG", { day: "numeric", month: "short" })}</strong></div>
      </div>
      <section className="demo-section">
        <div className="demo-section-heading"><div><p className="eyebrow">SCHOOL MANAGEMENT</p><h2>Explore the platform</h2></div><span>{workspace.campuses.join(" · ")}</span></div>
        <div className="demo-module-grid">
          {modules.map((module, index) => (
            <Link className="demo-module-card" href={`/demo/${workspaceId}/${module.key}`} key={module.key}>
              <span className="demo-module-number">0{index + 1}</span>
              <h3>{module.title}</h3><p>{module.description}</p><span className="module-open">Explore area <span aria-hidden="true">↗</span></span>
            </Link>
          ))}
        </div>
      </section>
      <section className="demo-structure">
        <div><p className="eyebrow">YOUR SCHOOL STRUCTURE</p><h2>One administration. Multiple divisions.</h2><p>Nursery, Primary and Secondary sit under the same school administration, with campus and division permissions designed to keep responsibilities appropriately separated.</p></div>
        <div className="demo-chip-row">{workspace.divisions.map((division) => <span key={division}>{division}</span>)}</div>
      </section>
      <Link className="workspace-link" href="/demo">← All your school workspaces</Link>
    </section>
  );
}
