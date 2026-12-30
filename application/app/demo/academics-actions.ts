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
const modulePath = (id: string, query = "") => `/demo/${id}/academics`;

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
  if (!context.divisions.some((d) => d.id === divisionId) ||
      (campusId && !context.campuses.some((c) => c.id === campusId))) {
    redirect(modulePath(workspaceId, "?error=invalid_scope"));
  }
  const { error } = await supabase.from("school_classes").insert({
    institution_id: context.institution_id, name, code, campus_id: campusId || null,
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
