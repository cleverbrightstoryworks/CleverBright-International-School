"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

type DemoContext = {
  institution_id: string;
  participant_role: string;
  campuses: { id: string; name: string }[];
  divisions: { id: string; name: string }[];
};

const managers = ["proprietor", "school_administrator", "principal"];
const administrators = ["proprietor", "school_administrator"];
const modulePath = (id: string, query = "") => `/demo/${id}/academics${query}`;

async function getContext(workspaceId: string, roles: string[]) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data, error } = await supabase.rpc("get_my_demo_workspace_context", { p_workspace_id: workspaceId });
  const context = (data ?? [])[0] as DemoContext | undefined;
  if (error || !context) redirect("/demo");
  if (!roles.includes(context.participant_role)) redirect(modulePath(workspaceId, "?error=not_authorized"));
  return { supabase, context };
}


export async function createAcademicYear(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const name = String(formData.get("name") ?? "").trim();
  const startsOn = String(formData.get("starts_on") ?? "").trim();
  const endsOn = String(formData.get("ends_on") ?? "").trim();
  if (!workspaceId || name.length < 3 || name.length > 80 ||
      !/^\d{4}-\d{2}-\d{2}$/.test(startsOn) ||
      !/^\d{4}-\d{2}-\d{2}$/.test(endsOn) || endsOn < startsOn) {
    redirect(modulePath(workspaceId, "?error=invalid_year"));
  }
  const { supabase, context } = await getContext(workspaceId, managers);
  const { error } = await supabase.from("academic_years").insert({
    institution_id: context.institution_id, name, starts_on: startsOn, ends_on: endsOn,
  });
  if (error) redirect(modulePath(workspaceId, "?error=year_save_failed"));
  revalidatePath(modulePath(workspaceId));
  redirect(modulePath(workspaceId, "?created=year"));
}

export async function createAcademicTerm(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const yearId = String(formData.get("academic_year_id") ?? "").trim();
  const name = String(formData.get("name") ?? "").trim();
  const startsOn = String(formData.get("starts_on") ?? "").trim();
  const endsOn = String(formData.get("ends_on") ?? "").trim();
  if (!workspaceId || !yearId || name.length < 2 || name.length > 80 ||
      !/^\d{4}-\d{2}-\d{2}$/.test(startsOn) ||
      !/^\d{4}-\d{2}-\d{2}$/.test(endsOn) || endsOn < startsOn) {
    redirect(modulePath(workspaceId, "?error=invalid_term"));
  }
  const { supabase, context } = await getContext(workspaceId, managers);
  const { data: year } = await supabase.from("academic_years")
    .select("id,starts_on,ends_on").eq("id", yearId)
    .eq("institution_id", context.institution_id).maybeSingle();
  if (!year || startsOn < year.starts_on || endsOn > year.ends_on) {
    redirect(modulePath(workspaceId, "?error=invalid_term"));
  }
  const { error } = await supabase.from("terms").insert({
    institution_id: context.institution_id, academic_year_id: yearId,
    name, starts_on: startsOn, ends_on: endsOn,
  });
  if (error) redirect(modulePath(workspaceId, "?error=term_save_failed"));
  revalidatePath(modulePath(workspaceId));
  redirect(modulePath(workspaceId, "?created=term"));
}

export async function createSchoolClass(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const name = String(formData.get("name") ?? "").trim();
  const code = String(formData.get("code") ?? "").trim().toUpperCase();
  const campusId = String(formData.get("campus_id") ?? "").trim();
  const divisionId = String(formData.get("division_id") ?? "").trim();
  const yearId = String(formData.get("academic_year_id") ?? "").trim();
  const capacityRaw = String(formData.get("capacity") ?? "").trim();
  const capacity = capacityRaw ? Number(capacityRaw) : null;
  if (!workspaceId || name.length < 1 || name.length > 100 || !/^[A-Z0-9_-]{1,30}$/.test(code) ||
      !divisionId || !yearId || (capacity !== null && (!Number.isInteger(capacity) || capacity < 1))) {
    redirect(modulePath(workspaceId, "?error=invalid_class"));
  }
  const { supabase, context } = await getContext(workspaceId, managers);
  const resolvedCampusId = campusId || (context.campuses.length === 1 ? context.campuses[0].id : "");
  if (!context.divisions.some((d) => d.id === divisionId) ||
      (resolvedCampusId && !context.campuses.some((c) => c.id === resolvedCampusId))) {
    redirect(modulePath(workspaceId, "?error=invalid_scope"));
  }
  const { error } = await supabase.from("school_classes").insert({
    institution_id: context.institution_id, name, code, campus_id: resolvedCampusId || null,
    division_id: divisionId, academic_year_id: yearId, capacity,
  });
  if (error) redirect(modulePath(workspaceId, "?error=class_save_failed"));
  revalidatePath(modulePath(workspaceId));
  redirect(modulePath(workspaceId, "?created=class"));
}

export async function createSubject(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const name = String(formData.get("name") ?? "").trim();
  const code = String(formData.get("code") ?? "").trim().toUpperCase();
  const divisionId = String(formData.get("division_id") ?? "").trim();
  const description = String(formData.get("description") ?? "").trim();
  if (!workspaceId || name.length < 1 || name.length > 100 ||
      !/^[A-Z0-9_-]{1,30}$/.test(code) || description.length > 500) {
    redirect(modulePath(workspaceId, "?error=invalid_subject"));
  }
  const { supabase, context } = await getContext(workspaceId, managers);
  if (divisionId && !context.divisions.some((d) => d.id === divisionId)) {
    redirect(modulePath(workspaceId, "?error=invalid_scope"));
  }
  const { error } = await supabase.from("subjects").insert({
    institution_id: context.institution_id, name, code,
    division_id: divisionId || null, description: description || null,
  });
  if (error) redirect(modulePath(workspaceId, "?error=subject_save_failed"));
  revalidatePath(modulePath(workspaceId));
  redirect(modulePath(workspaceId, "?created=subject"));
}

export async function assignSubjectToClass(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const classId = String(formData.get("class_id") ?? "").trim();
  const subjectId = String(formData.get("subject_id") ?? "").trim();
  const termId = String(formData.get("term_id") ?? "").trim();
  if (!workspaceId || !classId || !subjectId || !termId) redirect(modulePath(workspaceId, "?error=invalid_assignment"));
  const { supabase, context } = await getContext(workspaceId, managers);
  const { error } = await supabase.from("class_subjects").insert({
    institution_id: context.institution_id, class_id: classId, subject_id: subjectId, term_id: termId,
  });
  if (error) redirect(modulePath(workspaceId, "?error=assignment_failed"));
  revalidatePath(modulePath(workspaceId));
  redirect(modulePath(workspaceId, "?created=assignment"));
}

export async function deleteClassSubjectAssignment(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const assignmentId = String(formData.get("assignment_id") ?? "").trim();
  if (!workspaceId || !assignmentId) redirect(modulePath(workspaceId));
  const { supabase, context } = await getContext(workspaceId, administrators);
  const { error } = await supabase.from("class_subjects").delete()
    .eq("id", assignmentId).eq("institution_id", context.institution_id);
  if (error) redirect(modulePath(workspaceId, "?error=assignment_delete_failed"));
  revalidatePath(modulePath(workspaceId));
  redirect(modulePath(workspaceId, "?updated=assignment"));
}


export async function createSchoolStaff(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const staffNumber = String(formData.get("staff_number") ?? "").trim().toUpperCase();
  const displayName = String(formData.get("display_name") ?? "").trim();
  const campusId = String(formData.get("campus_id") ?? "").trim();
  const divisionId = String(formData.get("division_id") ?? "").trim();
  if (!workspaceId || !/^[A-Z0-9_-]{1,30}$/.test(staffNumber) ||
      displayName.length < 2 || displayName.length > 120) {
    redirect(modulePath(workspaceId, "?error=invalid_staff"));
  }
  const { supabase, context } = await getContext(workspaceId, managers);
  const resolvedCampusId = campusId || (context.campuses.length === 1 ? context.campuses[0].id : "");
  const resolvedDivisionId = divisionId || (context.divisions.length === 1 ? context.divisions[0].id : "");
  if ((resolvedCampusId && !context.campuses.some((item) => item.id === resolvedCampusId)) ||
      (resolvedDivisionId && !context.divisions.some((item) => item.id === resolvedDivisionId))) {
    redirect(modulePath(workspaceId, "?error=invalid_scope"));
  }
  const { error } = await supabase.from("school_staff").insert({
    institution_id: context.institution_id, staff_number: staffNumber,
    display_name: displayName, campus_id: resolvedCampusId || null,
    division_id: resolvedDivisionId || null, staff_type: "teacher",
  });
  if (error) redirect(modulePath(workspaceId, "?error=staff_save_failed"));
  revalidatePath(modulePath(workspaceId));
  redirect(modulePath(workspaceId, "?created=staff"));
}

export async function createTimetableEntry(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const classSubjectId = String(formData.get("class_subject_id") ?? "").trim();
  const teacherId = String(formData.get("teacher_id") ?? "").trim();
  const day = Number(formData.get("day_of_week"));
  const startsAt = String(formData.get("starts_at") ?? "").trim();
  const endsAt = String(formData.get("ends_at") ?? "").trim();
  const room = String(formData.get("room") ?? "").trim();
  if (!workspaceId || !classSubjectId || !Number.isInteger(day) || day < 1 || day > 7 ||
      !/^([01]\d|2[0-3]):[0-5]\d$/.test(startsAt) ||
      !/^([01]\d|2[0-3]):[0-5]\d$/.test(endsAt) || endsAt <= startsAt || room.length > 80) {
    redirect(modulePath(workspaceId, "?error=invalid_timetable"));
  }
  const { supabase, context } = await getContext(workspaceId, managers);
  const { error } = await supabase.from("timetable_entries").insert({
    institution_id: context.institution_id, class_subject_id: classSubjectId,
    teacher_id: teacherId || null, day_of_week: day,
    starts_at: startsAt, ends_at: endsAt, room: room || null,
  });
  if (error) redirect(modulePath(workspaceId, "?error=timetable_save_failed"));
  revalidatePath(modulePath(workspaceId));
  redirect(modulePath(workspaceId, "?created=timetable"));
}

export async function cancelTimetableEntry(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const entryId = String(formData.get("entry_id") ?? "").trim();
  if (!workspaceId || !entryId) redirect(modulePath(workspaceId));
  const { supabase, context } = await getContext(workspaceId, administrators);
  const { error } = await supabase.from("timetable_entries").update({ status: "cancelled" })
    .eq("id", entryId).eq("institution_id", context.institution_id);
  if (error) redirect(modulePath(workspaceId, "?error=timetable_cancel_failed"));
  revalidatePath(modulePath(workspaceId));
  redirect(modulePath(workspaceId, "?updated=timetable"));
}
