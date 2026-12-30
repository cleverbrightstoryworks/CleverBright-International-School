import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { createStaffRecord, updateStaffStatus } from "@/app/demo/staff-actions";

type Props = { workspaceId: string; searchParams?: Promise<{ error?: string; created?: string; updated?: string }> };
type Context = { institution_id: string; participant_role: string; campuses: { id: string; name: string }[]; divisions: { id: string; name: string }[] };
type Staff = { id: string; staff_number: string; display_name: string; staff_type: string; campus_id: string | null; division_id: string | null; status: string; created_at: string };

const managerRoles = ["proprietor", "school_administrator", "principal"];
const adminRoles = ["proprietor", "school_administrator"];
const statuses = ["active", "inactive", "archived"];

export default async function StaffModule({ workspaceId, searchParams }: Props) {
  const params = searchParams ? await searchParams : {};
  const supabase = await createClient();
  const { data: rows, error: contextError } = await supabase.rpc("get_my_demo_workspace_context", { p_workspace_id: workspaceId });
  const context = ((rows ?? []) as Context[])[0];
  if (contextError || !context) notFound();
  if (!managerRoles.includes(context.participant_role)) {
    return <section className="workspace-content"><Link className="workspace-link" href={`/demo/${workspaceId}`}>← Back to school overview</Link><p className="eyebrow">ROLE-RESTRICTED AREA</p><h1>Staff administration is restricted.</h1><p className="workspace-lead">Your assigned demonstration role does not include staff management.</p></section>;
  }
  const { data, error } = await supabase.from("school_staff")
    .select("id,staff_number,display_name,staff_type,campus_id,division_id,status,created_at")
    .eq("institution_id", context.institution_id).order("display_name").limit(200);
  const staff = (data ?? []) as Staff[];
  const canManage = adminRoles.includes(context.participant_role);
  const errorMessage = params.error === "not_authorized" ? "Your role does not permit this staff action."
    : params.error === "invalid_input" ? "Enter a valid staff number, name and staff category."
    : params.error === "invalid_scope" ? "Choose a campus and division available to this workspace."
    : params.error === "save_failed" ? "The staff record could not be saved. Check for a duplicate staff number."
    : params.error === "update_failed" ? "The staff status could not be updated." : null;

  return <section className="workspace-content admissions-module">
    <Link className="workspace-link" href={`/demo/${workspaceId}`}>← Back to school overview</Link>
    <p className="eyebrow">STAFF ADMINISTRATION · LIVE DEMO WORKFLOW</p>
    <h1>Staff directory.</h1>
    <p className="workspace-lead">Maintain staff records and their campus or division assignments under one school administration.</p>
    {params.created && <p className="form-success" role="status">Staff record created.</p>}
    {params.updated && <p className="form-success" role="status">Staff status updated.</p>}
    {errorMessage && <p className="form-alert" role="alert">{errorMessage}</p>}
    {error && <p className="form-alert" role="alert">The staff directory could not be loaded. Check database access and migrations.</p>}
    <div className="admissions-summary">
      <div><span>STAFF RECORDS (UP TO 200)</span><strong>{staff.length}</strong></div>
      <div><span>ACTIVE</span><strong>{staff.filter(x => x.status === "active").length}</strong></div>
      <div><span>TEACHERS</span><strong>{staff.filter(x => x.staff_type === "teacher").length}</strong></div>
      <div><span>SUPPORT</span><strong>{staff.filter(x => x.staff_type === "academic_support").length}</strong></div>
    </div>
    <div className="admissions-layout">
      <section className="control-panel"><p className="eyebrow">STAFF REGISTER</p><h2>Add staff record</h2>
        <form action={createStaffRecord} className="prospect-form">
          <input type="hidden" name="workspace_id" value={workspaceId} />
          <label>Staff number<input name="staff_number" required maxLength={30} placeholder="e.g. STF-001" /></label>
          <label>Staff name<input name="display_name" required minLength={2} maxLength={120} /></label>
          <label>Staff category<select name="staff_type" defaultValue="teacher"><option value="teacher">Teacher</option><option value="academic_support">Academic support</option></select></label>
          <label>Campus<select name="campus_id" defaultValue=""><option value="">All / not assigned</option>{context.campuses.map(x => <option key={x.id} value={x.id}>{x.name}</option>)}</select></label>
          <label>Division<select name="division_id" defaultValue=""><option value="">All / not assigned</option>{context.divisions.map(x => <option key={x.id} value={x.id}>{x.name}</option>)}</select></label>
          <button type="submit">Save staff record →</button>
        </form>
      </section>
      <section className="control-panel"><p className="eyebrow">SCHOOL DIRECTORY</p><h2>Staff records</h2>
        {!staff.length ? <p className="empty-note">No staff records yet. Add a fictional staff member to test the directory.</p> : <div className="admissions-list">
          {staff.map(item => <article className="admission-row" key={item.id}>
            <div className="admission-row-top"><div><span className="workspace-kicker">{item.staff_number}</span><h3>{item.display_name}</h3><p>{item.staff_type === "teacher" ? "Teacher" : "Academic support"}</p></div><span className={`admission-status status-${item.status}`}>{item.status}</span></div>
            <div className="admission-row-meta"><span>{context.campuses.find(x => x.id === item.campus_id)?.name || "All / unassigned campuses"}</span><span>{context.divisions.find(x => x.id === item.division_id)?.name || "All / unassigned divisions"}</span><span>Added {new Date(item.created_at).toLocaleDateString("en-NG")}</span></div>
            {canManage && <form action={updateStaffStatus} className="admission-status-form"><input type="hidden" name="workspace_id" value={workspaceId} /><input type="hidden" name="staff_id" value={item.id} /><label>Update status<select name="status" defaultValue={item.status}>{statuses.map(s => <option key={s} value={s}>{s}</option>)}</select></label><button type="submit">Update</button></form>}
          </article>)}
        </div>}
      </section>
    </div>
    <p className="workspace-footnote">Use fictional staff details only. Staff records in this demonstration are isolated to this school workspace. Portal-account linking and invitation management are separate controls and are not implied by a directory entry.</p>
  </section>;
}
