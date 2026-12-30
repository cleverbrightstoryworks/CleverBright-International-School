import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import AdmissionsModule from "@/components/admissions-module";
import StudentsModule from "@/components/students-module";
import AcademicsModule from "@/components/academics-module";
import StaffModule from "@/components/staff-module";
import FeesModule from "@/components/fees-module";

type Props = { params: Promise<{ workspaceId: string; module: string }>; searchParams: Promise<{ error?: string; detail?: string; created?: string; updated?: string }> };
type Workspace = { workspace_id: string; institution_name: string; display_label: string; demo_role: string };

const content: Record<string, { title: string; intro: string; capabilities: string[]; outcome: string }> = {
  dashboard: { title: "School overview", intro: "A shared operational view for leadership, with important school activity brought into one place.", capabilities: ["School-wide operational summary", "Campus and division overview", "Important notices and reminders", "Role-specific shortcuts"], outcome: "Leadership can see the school at a glance while each user works within their assigned access." },
  admissions: { title: "Admissions management", intro: "A clear admissions journey from the first enquiry to a confirmed placement.", capabilities: ["Capture and review enquiries", "Track applications and required documents", "Record admission decisions", "Prepare class and division placement"], outcome: "A school team can see where every application stands and what needs attention next." },
  students: { title: "Student information", intro: "A structured student record designed to follow each learner through the school.", capabilities: ["Student profiles and identifiers", "Guardian and emergency contacts", "Campus, division and class placement", "Enrolment history and status"], outcome: "Authorised staff can work from one consistent student record instead of disconnected spreadsheets." },
  academics: { title: "Academic administration", intro: "Bring academic organisation and daily learning administration together.", capabilities: ["Academic years and terms", "Classes, subjects and timetables", "Attendance registers", "Assessment and result workflows"], outcome: "School leaders can coordinate academic activity across divisions under one administration." },
  fees: { title: "Fees and finance", intro: "A school-fee workspace that supports transparent billing and account follow-up.", capabilities: ["Configure fee schedules by division", "Prepare student invoices", "Track balances and payment status", "Review finance summaries"], outcome: "The school can understand expected fees, recorded payments and outstanding balances." },
  staff: { title: "Staff and permissions", intro: "Give every staff member access according to their responsibilities.", capabilities: ["Staff profiles and assignments", "Role-based permissions", "Campus and division scope", "Account status and access review"], outcome: "Central administration can maintain oversight while campus teams see only their permitted work." },
  communications: { title: "School communications", intro: "Keep school messages organised and connected to the right audience.", capabilities: ["School-wide announcements", "Division and campus notices", "Parent and guardian messaging", "Communication history"], outcome: "Important updates can reach the intended school community with a clear record." },
};

export default async function DemoModulePage({ params, searchParams }: Props) {
  const { workspaceId, module } = await params;
  if (module === "admissions") return <AdmissionsModule workspaceId={workspaceId} searchParams={searchParams} />;
  if (module === "students") return <StudentsModule workspaceId={workspaceId} searchParams={searchParams} />;
  if (module === "academics") return <AcademicsModule workspaceId={workspaceId} searchParams={searchParams} />;
  if (module === "staff") return <StaffModule workspaceId={workspaceId} searchParams={searchParams} />;
  if (module === "fees") return <FeesModule workspaceId={workspaceId} searchParams={searchParams} />;
  const item = content[module];
  if (!item) notFound();
  const supabase = await createClient();
  const { data } = await supabase.rpc("get_my_demo_workspaces");
  const workspace = ((data ?? []) as Workspace[]).find((row) => row.workspace_id === workspaceId);
  if (!workspace) notFound();

  return (
    <section className="workspace-content demo-module-page">
      <Link className="workspace-link" href={`/demo/${workspaceId}`}>← Back to {workspace.institution_name}</Link>
      <p className="eyebrow">SCHOOL PLATFORM · MODULE PREVIEW</p>
      <h1>{item.title}.</h1>
      <p className="workspace-lead">{item.intro}</p>
      <div className="module-preview-panel">
        <div><span className="workspace-kicker">WHAT THIS AREA SUPPORTS</span><h2>Designed around real school operations.</h2><p>These are the workflows planned for this area. The live data-entry and reporting functions are being connected in the next implementation stage.</p></div>
        <ul>{item.capabilities.map((capability) => <li key={capability}>{capability}</li>)}</ul>
      </div>
      <div className="module-outcome"><p className="eyebrow">INTENDED OUTCOME</p><p>{item.outcome}</p></div>
      <p className="workspace-footnote">This is a product preview, not a live student or finance record. No real student information is used in this demonstration.</p>
    </section>
  );
}
