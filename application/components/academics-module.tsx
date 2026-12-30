import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { assignSubjectToClass, createAcademicTerm, createAcademicYear, createSchoolClass, createSubject, deleteClassSubjectAssignment } from "@/app/demo/academics-actions";

type Props = { workspaceId: string; searchParams?: Promise<{ error?: string; created?: string; updated?: string }> };
type Context = { institution_id: string; participant_role: string; campuses: { id: string; name: string }[]; divisions: { id: string; name: string }[] };
type AcademicYear = { id: string; name: string; status: string };
type Term = { id: string; name: string; academic_year_id: string };
type SchoolClass = { id: string; name: string; code: string; campus_id: string | null; division_id: string; academic_year_id: string; capacity: number | null; status: string };
type Subject = { id: string; name: string; code: string; division_id: string | null; description: string | null; status: string };
type Assignment = { id: string; class_id: string; subject_id: string; term_id: string };

const managerRoles = ["proprietor", "school_administrator", "principal"];
const adminRoles = ["proprietor", "school_administrator"];

export default async function AcademicsModule({ workspaceId, searchParams }: Props) {
  const params = searchParams ? await searchParams : {};
  const supabase = await createClient();
  const { data: contextRows, error: contextError } = await supabase.rpc("get_my_demo_workspace_context", { p_workspace_id: workspaceId });
  const context = ((contextRows ?? []) as Context[])[0];
  if (contextError || !context) notFound();

  const canView = ["proprietor", "school_administrator", "principal", "teacher"].includes(context.participant_role);
  if (!canView) return <section className="workspace-content"><Link className="workspace-link" href={`/demo/${workspaceId}`}>← Back to school overview</Link><p className="eyebrow">ROLE-RESTRICTED AREA</p><h1>Academic administration is restricted.</h1><p className="workspace-lead">Your demonstration role does not include academic structure access.</p></section>;

  const [yearsResult, termsResult, classesResult, subjectsResult, assignmentsResult] = await Promise.all([
    supabase.from("academic_years").select("id,name,status").eq("institution_id", context.institution_id).order("starts_on", { ascending: false }),
    supabase.from("terms").select("id,name,academic_year_id").eq("institution_id", context.institution_id).order("starts_on"),
    supabase.from("school_classes").select("id,name,code,campus_id,division_id,academic_year_id,capacity,status").eq("institution_id", context.institution_id).order("name"),
    supabase.from("subjects").select("id,name,code,division_id,description,status").eq("institution_id", context.institution_id).order("name"),
    supabase.from("class_subjects").select("id,class_id,subject_id,term_id").eq("institution_id", context.institution_id),
  ]);
  const years = (yearsResult.data ?? []) as AcademicYear[];
  const terms = (termsResult.data ?? []) as Term[];
  const classes = (classesResult.data ?? []) as SchoolClass[];
  const subjects = (subjectsResult.data ?? []) as Subject[];
  const assignments = (assignmentsResult.data ?? []) as Assignment[];
  const hasLoadError = [yearsResult, termsResult, classesResult, subjectsResult, assignmentsResult].some((result) => result.error);
  const canManage = managerRoles.includes(context.participant_role);
  const canDelete = adminRoles.includes(context.participant_role);
  const errorMessage = params.error === "not_authorized" ? "Your role does not permit academic administration." :
    params.error === "invalid_year" ? "Enter a valid academic year name and date range." :
    params.error === "year_save_failed" ? "The academic year could not be saved. Check for a duplicate name." :
    params.error === "invalid_term" ? "Choose a valid term date range inside the selected academic year." :
    params.error === "term_save_failed" ? "The term could not be saved. Check for a duplicate term name." :
    params.error === "invalid_class" ? "Enter a valid class name, code, division, academic year and capacity." :
    params.error === "invalid_subject" ? "Enter a valid subject name and code." :
    params.error === "invalid_scope" ? "Choose a campus or division belonging to this school." :
    params.error === "class_save_failed" ? "The class could not be saved. Check for a duplicate name or code." :
    params.error === "subject_save_failed" ? "The subject could not be saved. Check for a duplicate name or code." :
    params.error === "assignment_failed" ? "The subject could not be assigned. Confirm the class, subject division and term belong together." :
    params.error === "assignment_delete_failed" ? "The assignment could not be removed." : null;
  const notice = params.created === "year" ? "Academic year created." :
    params.created === "term" ? "Academic term created." :
    params.created === "class" ? "Class created." :
    params.created === "subject" ? "Subject created." :
    params.created === "assignment" ? "Subject assigned to class and term." :
    params.updated === "assignment" ? "Class-subject assignment removed." : null;

  return (
    <section className="workspace-content admissions-module">
      <Link className="workspace-link" href={`/demo/${workspaceId}`}>← Back to school overview</Link>
      <p className="eyebrow">ACADEMIC ADMINISTRATION · LIVE DEMO WORKFLOW</p>
      <h1>Academic structure.</h1>
      <p className="workspace-lead">Organise classes and subjects across Nursery, Primary and Secondary divisions, physical campuses, academic years and terms.</p>
      {notice && <p className="form-success" role="status">{notice}</p>}
      {errorMessage && <p className="form-alert" role="alert">{errorMessage}</p>}
      {hasLoadError && <p className="form-alert" role="alert">Some academic records could not be loaded. Apply migration 0010 and confirm your role access.</p>}
      <div className="admissions-summary">
        <div><span>ACADEMIC YEARS</span><strong>{years.length}</strong></div>
        <div><span>CLASSES</span><strong>{classes.length}</strong></div>
        <div><span>SUBJECTS</span><strong>{subjects.length}</strong></div>
        <div><span>CLASS SUBJECT LINKS</span><strong>{assignments.length}</strong></div>
      </div>
      {canManage && <section className="control-panel">
        <p className="eyebrow">SCHOOL CALENDAR</p><h2>Academic years and terms</h2>
        <div className="admissions-layout">
          <form action={createAcademicYear} className="prospect-form">
            <input type="hidden" name="workspace_id" value={workspaceId} />
            <label>Academic year name<input name="name" required maxLength={80} placeholder="e.g. 2026/2027" /></label>
            <div className="admissions-field-row">
              <label>Starts on<input name="starts_on" type="date" required /></label>
              <label>Ends on<input name="ends_on" type="date" required /></label>
            </div>
            <button type="submit">Create academic year</button>
          </form>
          <form action={createAcademicTerm} className="prospect-form">
            <input type="hidden" name="workspace_id" value={workspaceId} />
            <label>Academic year<select name="academic_year_id" required defaultValue=""><option value="" disabled>Select year</option>{years.map((y) => <option key={y.id} value={y.id}>{y.name}</option>)}</select></label>
            <label>Term name<input name="name" required maxLength={80} placeholder="e.g. First Term" /></label>
            <div className="admissions-field-row">
              <label>Starts on<input name="starts_on" type="date" required /></label>
              <label>Ends on<input name="ends_on" type="date" required /></label>
            </div>
            <button type="submit" disabled={!years.length}>Create term</button>
          </form>
        </div>
        <div className="admission-row-meta">{years.map((year) => <span key={year.id}>{year.name}: {terms.filter((term) => term.academic_year_id === year.id).map((term) => term.name).join(", ") || "No terms yet"}</span>)}</div>
      </section>}
      {canManage && <div className="admissions-layout">
        <section className="control-panel">
          <p className="eyebrow">CLASS REGISTER</p><h2>Create a class</h2>
          {!years.length ? <p className="empty-note">Create an academic year before adding classes.</p> : <form action={createSchoolClass} className="prospect-form">
            <input type="hidden" name="workspace_id" value={workspaceId} />
            <label>Class name<input name="name" required maxLength={100} placeholder="e.g. Primary 4 Gold" /></label>
            <label>Class code<input name="code" required maxLength={30} placeholder="e.g. P4-G" /></label>
            <div className="admissions-field-row">
              <label>Division<select name="division_id" required defaultValue=""><option value="" disabled>Select division</option>{context.divisions.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}</select></label>
              <label>Campus<select name="campus_id" defaultValue=""><option value="">Shared / not assigned</option>{context.campuses.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}</select></label>
            </div>
            <label>Academic year<select name="academic_year_id" required defaultValue=""><option value="" disabled>Select year</option>{years.map((y) => <option key={y.id} value={y.id}>{y.name} · {y.status}</option>)}</select></label>
            <label>Capacity (optional)<input name="capacity" type="number" min="1" step="1" /></label>
            <button type="submit">Create class <span aria-hidden="true">→</span></button>
          </form>}
        </section>
        <section className="control-panel">
          <p className="eyebrow">SUBJECT CATALOGUE</p><h2>Add a subject</h2>
          <form action={createSubject} className="prospect-form">
            <input type="hidden" name="workspace_id" value={workspaceId} />
            <label>Subject name<input name="name" required maxLength={100} placeholder="e.g. Mathematics" /></label>
            <label>Subject code<input name="code" required maxLength={30} placeholder="e.g. MATH" /></label>
            <label>Division<select name="division_id" defaultValue=""><option value="">Shared across divisions</option>{context.divisions.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}</select></label>
            <label>Description (optional)<textarea name="description" rows={3} maxLength={500} /></label>
            <button type="submit">Add subject <span aria-hidden="true">→</span></button>
          </form>
        </section>
      </div>}
      <div className="admissions-layout">
        <section className="control-panel">
          <p className="eyebrow">CLASSES</p><h2>Class register</h2>
          {!classes.length ? <p className="empty-note">No classes have been created for this school yet.</p> : <div className="admissions-list">{classes.map((item) => <article className="admission-row" key={item.id}>
            <div className="admission-row-top"><div><span className="workspace-kicker">{item.code}</span><h3>{item.name}</h3><p>{context.divisions.find((d) => d.id === item.division_id)?.name ?? "Division"} · {context.campuses.find((c) => c.id === item.campus_id)?.name ?? "Shared campus scope"}</p></div><span className="admission-status">{item.status}</span></div>
            <div className="admission-row-meta"><span>{years.find((y) => y.id === item.academic_year_id)?.name ?? "Academic year"}</span><span>{item.capacity ? `Capacity ${item.capacity}` : "Capacity not set"}</span><span>{assignments.filter((a) => a.class_id === item.id).length} subject links</span></div>
          </article>)}</div>}
        </section>
        <section className="control-panel">
          <p className="eyebrow">SUBJECTS</p><h2>Subject catalogue</h2>
          {!subjects.length ? <p className="empty-note">No subjects have been added yet.</p> : <div className="admissions-list">{subjects.map((item) => <article className="admission-row" key={item.id}>
            <div className="admission-row-top"><div><span className="workspace-kicker">{item.code}</span><h3>{item.name}</h3><p>{item.division_id ? context.divisions.find((d) => d.id === item.division_id)?.name ?? "Division-specific" : "Shared across divisions"}</p></div><span className="admission-status">{item.status}</span></div>
            {item.description && <p>{item.description}</p>}
          </article>)}</div>}
        </section>
      </div>
      {canManage && <section className="control-panel">
        <p className="eyebrow">CURRICULUM SETUP</p><h2>Assign a subject to a class</h2>
        {!classes.length || !subjects.length || !terms.length ? <p className="empty-note">Create a class and subject, and ensure the academic year has at least one term before assigning curriculum subjects.</p> : <form action={assignSubjectToClass} className="prospect-form">
          <input type="hidden" name="workspace_id" value={workspaceId} />
          <label>Class<select name="class_id" required defaultValue=""><option value="" disabled>Select class</option>{classes.map((c) => <option key={c.id} value={c.id}>{c.name} · {c.code}</option>)}</select></label>
          <label>Subject<select name="subject_id" required defaultValue=""><option value="" disabled>Select subject</option>{subjects.map((s) => <option key={s.id} value={s.id}>{s.name} · {s.code}</option>)}</select></label>
          <label>Term<select name="term_id" required defaultValue=""><option value="" disabled>Select term</option>{terms.map((t) => <option key={t.id} value={t.id}>{years.find((y) => y.id === t.academic_year_id)?.name ?? "Year"} · {t.name}</option>)}</select></label>
          <button type="submit">Assign subject <span aria-hidden="true">→</span></button>
        </form>}
        <h2>Current class-subject assignments</h2>
        {!assignments.length ? <p className="empty-note">No subject assignments have been recorded.</p> : <div className="admissions-list">{assignments.map((a) => <article className="admission-row" key={a.id}>
          <div><h3>{classes.find((c) => c.id === a.class_id)?.name ?? "Class"} · {subjects.find((s) => s.id === a.subject_id)?.name ?? "Subject"}</h3><p>{terms.find((t) => t.id === a.term_id)?.name ?? "Term"}</p></div>
          {canDelete && <form action={deleteClassSubjectAssignment}><input type="hidden" name="workspace_id" value={workspaceId} /><input type="hidden" name="assignment_id" value={a.id} /><button type="submit">Remove assignment</button></form>}
        </article>)}</div>}
      </section>}
      <p className="workspace-footnote">Use fictional school structure and sample data only in this demonstration. Class records belong to one institution, division, campus scope and academic year; subject assignments must match the class division and year.</p>
    </section>
  );
}
