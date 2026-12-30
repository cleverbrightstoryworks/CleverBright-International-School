"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

type DemoContext = { institution_id: string; participant_role: string; campuses: { id: string; name: string }[]; divisions: { id: string; name: string }[] };
const managers = ["proprietor", "school_administrator", "principal"];
const admins = ["proprietor", "school_administrator"];
const staffTypes = new Set(["teacher", "academic_support"]);
const statuses = new Set(["active", "inactive", "archived"]);
const path = (id: string, query = "") => `/demo/${id}/staff${query}`;

async function getContext(workspaceId: string, roles: string[]) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data, error } = await supabase.rpc("get_my_demo_workspace_context", { p_workspace_id: workspaceId });
  const context = (data ?? [])[0] as DemoContext | undefined;
  if (error || !context) redirect("/demo");
  if (!roles.includes(context.participant_role)) redirect(path(workspaceId, "?error=not_authorized"));
  return { supabase, context };
}

export async function createStaffRecord(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const staffNumber = String(formData.get("staff_number") ?? "").trim().toUpperCase();
  const displayName = String(formData.get("display_name") ?? "").trim();
  const staffType = String(formData.get("staff_type") ?? "teacher");
  const campusId = String(formData.get("campus_id") ?? "").trim();
  const divisionId = String(formData.get("division_id") ?? "").trim();
  if (!workspaceId || !/^[A-Z0-9_-]{1,30}$/.test(staffNumber) || displayName.length < 2 || displayName.length > 120 || !staffTypes.has(staffType)) {
    redirect(path(workspaceId, "?error=invalid_input"));
  }
  const { supabase, context } = await getContext(workspaceId, managers);
  const resolvedCampusId = campusId || (context.campuses.length === 1 ? context.campuses[0].id : "");
  const resolvedDivisionId = divisionId || (context.divisions.length === 1 ? context.divisions[0].id : "");
  if ((resolvedCampusId && !context.campuses.some((x) => x.id === resolvedCampusId)) || (resolvedDivisionId && !context.divisions.some((x) => x.id === resolvedDivisionId))) {
    redirect(path(workspaceId, "?error=invalid_scope"));
  }
  const { error } = await supabase.from("school_staff").insert({
    institution_id: context.institution_id, staff_number: staffNumber, display_name: displayName,
    staff_type: staffType, campus_id: resolvedCampusId || null, division_id: resolvedDivisionId || null,
  });
  if (error) redirect(path(workspaceId, "?error=save_failed"));
  revalidatePath(path(workspaceId));
  redirect(path(workspaceId, "?created=1"));
}

export async function updateStaffStatus(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const staffId = String(formData.get("staff_id") ?? "").trim();
  const status = String(formData.get("status") ?? "");
  if (!workspaceId || !staffId || !statuses.has(status)) redirect("/demo");
  const { supabase, context } = await getContext(workspaceId, admins);
  const { error } = await supabase.from("school_staff").update({ status })
    .eq("id", staffId).eq("institution_id", context.institution_id);
  if (error) redirect(path(workspaceId, "?error=update_failed"));
  revalidatePath(path(workspaceId));
  redirect(path(workspaceId, "?updated=1"));
}
