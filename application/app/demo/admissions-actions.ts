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

const validSources = new Set(["website", "walk_in", "phone", "referral", "social_media", "other"]);
const validStatuses = new Set(["new", "contacted", "application_sent", "under_review", "offered", "enrolled", "declined"]);

async function getDemoContext(workspaceId: string) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data, error } = await supabase.rpc("get_my_demo_workspace_context", { p_workspace_id: workspaceId });
  const context = (data ?? [])[0] as DemoContext | undefined;
  if (error || !context) redirect("/demo");
  if (!["proprietor", "school_administrator", "principal", "admissions_officer"].includes(context.participant_role)) {
    redirect(modulePath(workspaceId, "?error=not_authorized"));
  }
  return { supabase, user, context };
}

function modulePath(workspaceId: string, query = "") {
  return `/demo/${workspaceId}/admissions${query}`;
}

export async function createAdmissionEnquiry(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const firstName = String(formData.get("student_first_name") ?? "").trim();
  const lastName = String(formData.get("student_last_name") ?? "").trim();
  const guardianName = String(formData.get("guardian_name") ?? "").trim();
  const guardianEmail = String(formData.get("guardian_email") ?? "").trim().toLowerCase();
  const guardianPhone = String(formData.get("guardian_phone") ?? "").trim();
  const campusId = String(formData.get("campus_id") ?? "").trim();
  const divisionId = String(formData.get("division_id") ?? "").trim();
  const source = String(formData.get("source") ?? "other");
  const notes = String(formData.get("notes") ?? "").trim();

  if (!workspaceId || firstName.length < 1 || firstName.length > 80 ||
      lastName.length < 1 || lastName.length > 80 ||
      guardianName.length < 2 || guardianName.length > 120 ||
      guardianPhone.length > 40 || notes.length > 2000 ||
      (guardianEmail && (guardianEmail.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(guardianEmail))) ||
      !validSources.has(source)) {
    redirect(modulePath(workspaceId, "?error=invalid_input"));
  }

  const { supabase, user, context } = await getDemoContext(workspaceId);
  const resolvedCampusId = campusId || (context.campuses.length === 1 ? context.campuses[0].id : "");
  const resolvedDivisionId = divisionId || (context.divisions.length === 1 ? context.divisions[0].id : "");
  if ((resolvedCampusId && !context.campuses.some((campus) => campus.id === resolvedCampusId)) ||
      (resolvedDivisionId && !context.divisions.some((division) => division.id === resolvedDivisionId))) redirect(modulePath(workspaceId, "?error=invalid_scope"));

  const { error } = await supabase.from("admission_enquiries").insert({
    institution_id: context.institution_id,
    campus_id: resolvedCampusId || null,
    division_id: resolvedDivisionId || null,
    student_first_name: firstName,
    student_last_name: lastName,
    guardian_name: guardianName,
    guardian_email: guardianEmail || null,
    guardian_phone: guardianPhone || null,
    source,
    notes: notes || null,
    created_by: user.id,
  });
  if (error) redirect(modulePath(workspaceId, "?error=save_failed"));
  revalidatePath(modulePath(workspaceId));
  redirect(modulePath(workspaceId, "?created=1"));
}

export async function updateAdmissionEnquiryStatus(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const enquiryId = String(formData.get("enquiry_id") ?? "").trim();
  const status = String(formData.get("status") ?? "");
  if (!workspaceId || !enquiryId || !validStatuses.has(status)) redirect("/demo");

  const { supabase, context } = await getDemoContext(workspaceId);
  const { error } = await supabase.from("admission_enquiries")
    .update({ status })
    .eq("id", enquiryId)
    .eq("institution_id", context.institution_id);
  if (error) redirect(modulePath(workspaceId, "?error=update_failed"));
  revalidatePath(modulePath(workspaceId));
  redirect(modulePath(workspaceId, "?updated=1"));
}
