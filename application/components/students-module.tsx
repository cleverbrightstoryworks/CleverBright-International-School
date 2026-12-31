import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { createStudent, updateStudentStatus } from "@/app/demo/students-actions";

type Props = { workspaceId: string; searchParams?: Promise<{ error?: string; created?: string; updated?: string }> };
type Context = {
  institution_id: string;
  participant_role: string;
  campuses: { id: string; name: string }[];
  divisions: { id: string; name: string }[];
};
type Student = {
  id: string;
  student_number: string;
  first_name: string;
  last_name: string;
  status: string;
  enrollment_date: string;
  campus_id: string | null;
  division_id: string | null;
  admission_enquiry_id: string | null;
  created_at: string;
};
type EnquiryOption = { id: string; enquiry_number: string; student_first_name: string; student_last_name: string };

const statuses = ["active", "suspended", "withdrawn", "graduated"];
const creationRoles = ["proprietor", "school_administrator", "principal", "admissions_officer"];
const managementRoles = ["proprietor", "school_administrator", "principal"];

export default async function StudentsModule({ workspaceId, searchParams }: Props) {
  const params = searchParams ? await searchParams : {};
  const supabase = await createClient();
  const { data: contextRows, error: contextError } = await supabase.rpc("get_my_demo_workspace_context", { p_workspace_id: workspaceId });
  const context = ((contextRows ?? []) as Context[])[0];
  if (contextError || !context) notFound();

  const canView = ["proprietor", "school_administrator", "principal", "teacher", "accountant", "admissions_officer"].includes(context.participant_role);
  if (!canView) return <section className="workspace-content"><Link className="workspace-link" href={`/demo/${workspaceId}`}>← Back to school overview</Link><p className="eyebrow">ROLE-RESTRICTED AREA</p><h1>Student records are restricted.</h1><p className="workspace-lead">Your assigned demonstration role does not include access to student records.</p></section>;

  const [{ data: students, error }, { data: enquiries }] = await Promise.all([
    supabase.from("students").select("id, student_number, first_name, last_name, status, enrollment_date, campus_id, division_id, admission_enquiry_id, created_at")
      .eq("institution_id", context.institution_id).order("created_at", { ascending: false }).limit(150),
    supabase.from("admission_enquiries").select("id, enquiry_number, student_first_name, student_last_name")
      .eq("institution_id", context.institution_id).in("status", ["offered", "enrolled"]).order("created_at", { ascending: false }).limit(100),
  ]);

  const canCreate = creationRoles.includes(context.participant_role);
  const canManage = managementRoles.includes(context.participant_role);
  const errorMessage = params.error === "invalid_input" ? "Check the student names and enrolment date." :
    params.error === "invalid_scope" ? "Choose a campus or division belonging to this school." :
    params.error === "invalid_enquiry" ? "The selected admissions enquiry does not belong to this school." :
    params.error === "save_failed" ? "The student record could not be saved." :
    params.error === "update_failed" ? "The student status could not be updated." :
    params.error === "not_authorized" ? "Your role does not permit that student-record action." : null;

  return (
    <section className="workspace-content students-module">
      <Link className="workspace-link" href={`/demo/${workspaceId}`}>← Back to school overview</Link>
      <p className="eyebrow">STUDENT INFORMATION · LIVE DEMO WORKFLOW</p>
      <h1>Student directory.</h1>
      <p className="workspace-lead">Maintain a school-wide student register with campus and division placement under one administration.</p>
      {params.created === "1" && <p className="form-success" role="status">Student record created.</p>}
      {params.updated === "1" && <p className="form-success" role="status">Student status updated.</p>}
      {errorMessage && <p className="form-alert" role="alert">{errorMessage}</p>}
      {error && <p className="form-alert" role="alert">Student records could not be loaded. Check the database migration and access policies.</p>}
      <div className="admissions-summary">
        <div><span>RECENT STUDENTS (UP TO 150)</span><strong>{students?.length ?? 0}</strong></div>
        <div><span>ACTIVE</span><strong>{students?.filter((item) => item.status === "active").length ?? 0}</strong></div>
        <div><span>SUSPENDED</span><strong>{students?.filter((item) => item.status === "suspended").length ?? 0}</strong></div>
        <div><span>DIVISIONS</span><strong>{context.divisions.length}</strong></div>
      </div>
      <div className="admissions-layout">
        {canCreate && <section className="control-panel">
          <p className="eyebrow">NEW STUDENT RECORD</p><h2>Enrol a student</h2>
          <form action={createStudent} className="prospect-form">
            <input type="hidden" name="workspace_id" value={workspaceId} />
            <div className="admissions-field-row">
              <label>First name<input name="first_name" required maxLength={80} /></label>
              <label>Last name<input name="last_name" required maxLength={80} /></label>
            </div>
            <div className="admissions-field-row">
              <label>Campus<select name="campus_id" defaultValue=""><option value="">Not assigned</option>{context.campuses.map((campus) => <option key={campus.id} value={campus.id}>{campus.name}</option>)}</select></label>
              <label>Division<select name="division_id" defaultValue=""><option value="">Not assigned</option>{context.divisions.map((division) => <option key={division.id} value={division.id}>{division.name}</option>)}</select></label>
            </div>
            <label>Linked admissions enquiry<select name="admission_enquiry_id" defaultValue=""><option value="">No linked enquiry</option>{((enquiries ?? []) as EnquiryOption[]).map((enquiry) => <option key={enquiry.id} value={enquiry.id}>{enquiry.enquiry_number} · {enquiry.student_first_name} {enquiry.student_last_name}</option>)}</select></label>
            <label>Enrolment date<input name="enrollment_date" type="date" defaultValue={new Date().toISOString().slice(0, 10)} required /></label>
            <label>Internal notes<textarea name="notes" rows={3} maxLength={2000} /></label>
            <button type="submit">Create student record <span aria-hidden="true">→</span></button>
          </form>
        </section>}
        <section className="control-panel">
          <p className="eyebrow">SCHOOL REGISTER</p><h2>Student records</h2>
          {!students?.length ? <p className="empty-note">No student records yet. Add an enrolled learner to begin the register.</p> : (
            <div className="admissions-list">
              {students.map((student: Student) => (
                <article className="admission-row" key={student.id}>
                  <div className="admission-row-top"><div><span className="workspace-kicker">{student.student_number}</span><h3>{student.first_name} {student.last_name}</h3><p>{context.campuses.find((campus) => campus.id === student.campus_id)?.name || "Campus unassigned"} · {context.divisions.find((division) => division.id === student.division_id)?.name || "Division unassigned"}</p></div><span className="admission-status">{student.status}</span></div>
                  <div className="admission-row-meta"><span>Enrolled {new Date(student.enrollment_date).toLocaleDateString("en-NG")}</span><span>{student.admission_enquiry_id ? "Admissions enquiry linked" : "Direct enrolment"}</span></div>
                  {canManage && <form action={updateStudentStatus} className="admission-status-form"><input type="hidden" name="workspace_id" value={workspaceId} /><input type="hidden" name="student_id" value={student.id} /><label>Update status<select name="status" defaultValue={student.status}>{statuses.map((status) => <option key={status} value={status}>{status}</option>)}</select></label><button type="submit">Update</button></form>}
                </article>
              ))}
            </div>
          )}
        </section>
      </div>
      <p className="workspace-footnote">This is a demonstration register. Use synthetic learner details only; real student information must not be entered into the demo.</p>
    </section>
  );
}
