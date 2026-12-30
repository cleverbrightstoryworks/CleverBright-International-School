import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { createAdmissionEnquiry, updateAdmissionEnquiryStatus } from "@/app/demo/admissions-actions";

type Props = { workspaceId: string };
type Context = {
  institution_id: string;
  participant_role: string;
  campuses: { id: string; name: string }[];
  divisions: { id: string; name: string }[];
};
type Enquiry = {
  id: string;
  enquiry_number: string;
  student_first_name: string;
  student_last_name: string;
  guardian_name: string;
  guardian_email: string | null;
  guardian_phone: string | null;
  source: string;
  status: string;
  campus_id: string | null;
  division_id: string | null;
  created_at: string;
};
type SearchParams = { error?: string; created?: string; updated?: string };

const statuses = ["new", "contacted", "application_sent", "under_review", "offered", "enrolled", "declined"];

export default async function AdmissionsModule({ workspaceId, searchParams }: Props & { searchParams?: Promise<SearchParams> }) {
  const params = searchParams ? await searchParams : {};
  const supabase = await createClient();
  const { data: contextRows, error: contextError } = await supabase.rpc("get_my_demo_workspace_context", { p_workspace_id: workspaceId });
  const context = ((contextRows ?? []) as Context[])[0];
  if (contextError || !context) notFound();
  const canManageAdmissions = ["proprietor", "school_administrator", "principal", "admissions_officer"].includes(context.participant_role);
  if (!canManageAdmissions) {
    return <section className="workspace-content"><Link className="workspace-link" href={`/demo/${workspaceId}`}>← Back to school overview</Link><p className="eyebrow">ROLE-RESTRICTED AREA</p><h1>Admissions access is restricted.</h1><p className="workspace-lead">Your assigned demonstration role does not include admissions management. Ask the school administrator to issue an appropriate role if you need this area.</p></section>;
  }

  const { data: enquiries, error } = await supabase.from("admission_enquiries")
    .select("id, enquiry_number, student_first_name, student_last_name, guardian_name, guardian_email, guardian_phone, source, status, campus_id, division_id, created_at")
    .eq("institution_id", context.institution_id)
    .order("created_at", { ascending: false })
    .limit(100);

  const errorMessage = params.error === "invalid_input" ? "Check the required names and contact details." :
    params.error === "invalid_scope" ? "Choose a campus or division belonging to this school." :
    params.error === "save_failed" ? "The enquiry could not be saved. Check your access and try again." :
    params.error === "update_failed" ? "The enquiry status could not be updated." :
    params.error === "not_authorized" ? "Your demonstration role does not include admissions management." : null;

  return (
    <section className="workspace-content admissions-module">
      <Link className="workspace-link" href={`/demo/${workspaceId}`}>← Back to school overview</Link>
      <p className="eyebrow">ADMISSIONS · LIVE DEMO WORKFLOW</p>
      <h1>Admissions enquiries.</h1>
      <p className="workspace-lead">Capture prospective students, assign the right division and follow every enquiry through the admissions pipeline.</p>
      {params.created === "1" && <p className="form-success" role="status">New admissions enquiry saved.</p>}
      {params.updated === "1" && <p className="form-success" role="status">Enquiry status updated.</p>}
      {errorMessage && <p className="form-alert" role="alert">{errorMessage}</p>}
      {error && <p className="form-alert" role="alert">The admissions list could not be loaded. Check the database migration and access policies.</p>}
      <div className="admissions-summary">
        <div><span>RECENT ENQUIRIES (UP TO 100)</span><strong>{enquiries?.length ?? 0}</strong></div>
        <div><span>NEW</span><strong>{enquiries?.filter((item) => item.status === "new").length ?? 0}</strong></div>
        <div><span>UNDER REVIEW</span><strong>{enquiries?.filter((item) => item.status === "under_review").length ?? 0}</strong></div>
        <div><span>ENROLLED</span><strong>{enquiries?.filter((item) => item.status === "enrolled").length ?? 0}</strong></div>
      </div>
      <div className="admissions-layout">
        <section className="control-panel">
          <p className="eyebrow">NEW PROSPECTIVE STUDENT</p>
          <h2>Record an enquiry</h2>
          <form action={createAdmissionEnquiry} className="prospect-form">
            <input type="hidden" name="workspace_id" value={workspaceId} />
            <div className="admissions-field-row">
              <label>Student first name<input name="student_first_name" required minLength={1} maxLength={80} /></label>
              <label>Student last name<input name="student_last_name" required minLength={1} maxLength={80} /></label>
            </div>
            <label>Parent / guardian name<input name="guardian_name" required minLength={2} maxLength={120} /></label>
            <div className="admissions-field-row">
              <label>Guardian email<input name="guardian_email" type="email" maxLength={254} /></label>
              <label>Guardian phone<input name="guardian_phone" type="tel" maxLength={40} /></label>
            </div>
            <div className="admissions-field-row">
              <label>Campus<select name="campus_id" defaultValue=""><option value="">Not assigned</option>{context.campuses.map((campus) => <option key={campus.id} value={campus.id}>{campus.name}</option>)}</select></label>
              <label>Entry division<select name="division_id" defaultValue=""><option value="">Not assigned</option>{context.divisions.map((division) => <option key={division.id} value={division.id}>{division.name}</option>)}</select></label>
            </div>
            <label>Enquiry source<select name="source" defaultValue="other"><option value="website">Website</option><option value="walk_in">Walk-in</option><option value="phone">Phone</option><option value="referral">Referral</option><option value="social_media">Social media</option><option value="other">Other</option></select></label>
            <label>Internal notes<textarea name="notes" rows={3} maxLength={2000} /></label>
            <button type="submit">Save enquiry <span aria-hidden="true">→</span></button>
          </form>
        </section>
        <section className="control-panel">
          <p className="eyebrow">ADMISSIONS PIPELINE</p>
          <h2>Recent enquiries</h2>
          {!enquiries?.length ? <p className="empty-note">No enquiries yet. Add the first prospective student using the form.</p> : (
            <div className="admissions-list">
              {enquiries.map((item: Enquiry) => (
                <article className="admission-row" key={item.id}>
                  <div className="admission-row-top">
                    <div><span className="workspace-kicker">{item.enquiry_number}</span><h3>{item.student_first_name} {item.student_last_name}</h3><p>{item.guardian_name} · {item.guardian_email || item.guardian_phone || "No contact detail"}</p></div>
                    <span className={`admission-status status-${item.status}`}>{item.status.replaceAll("_", " ")}</span>
                  </div>
                  <div className="admission-row-meta"><span>{context.campuses.find((campus) => campus.id === item.campus_id)?.name || "Campus unassigned"}</span><span>{context.divisions.find((division) => division.id === item.division_id)?.name || "Division unassigned"}</span><span>{item.source.replaceAll("_", " ")}</span><span>{new Date(item.created_at).toLocaleDateString("en-NG")}</span></div>
                  <form action={updateAdmissionEnquiryStatus} className="admission-status-form">
                    <input type="hidden" name="workspace_id" value={workspaceId} />
                    <input type="hidden" name="enquiry_id" value={item.id} />
                    <label>Update stage<select name="status" defaultValue={item.status}>{statuses.map((status) => <option value={status} key={status}>{status.replaceAll("_", " ")}</option>)}</select></label>
                    <button type="submit">Update</button>
                  </form>
                </article>
              ))}
            </div>
          )}
        </section>
      </div>
      <p className="workspace-footnote">Use synthetic prospect information only in this demonstration. Records are isolated to this school workspace and are not visible to other prospects.</p>
    </section>
  );
}
