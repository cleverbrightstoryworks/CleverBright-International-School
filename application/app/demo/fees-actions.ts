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

const readRoles = ["proprietor", "school_administrator", "principal", "accountant"];
const manageRoles = ["proprietor", "school_administrator", "accountant"];
const methods = new Set(["cash", "bank_transfer", "pos", "cheque", "other"]);
const pathFor = (id: string, query = "") => `/demo/${id}/fees${query}`;

async function getContext(workspaceId: string, roles: string[]) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data, error } = await supabase.rpc("get_my_demo_workspace_context", { p_workspace_id: workspaceId });
  const context = (data ?? [])[0] as DemoContext | undefined;
  if (error || !context) redirect("/demo");
  if (!roles.includes(context.participant_role)) redirect(pathFor(workspaceId, "?error=not_authorized"));
  return { supabase, user, context };
}

function validMoney(value: string) {
  return /^\d{1,10}(\.\d{1,2})?$/.test(value) && Number.isFinite(Number(value)) && Number(value) > 0;
}

export async function createFeeSchedule(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const name = String(formData.get("name") ?? "").trim();
  const period = String(formData.get("billing_period") ?? "").trim();
  const amountRaw = String(formData.get("amount") ?? "").trim();
  const currency = String(formData.get("currency_code") ?? "NGN").trim().toUpperCase();
  const campusId = String(formData.get("campus_id") ?? "").trim();
  const divisionId = String(formData.get("division_id") ?? "").trim();
  const description = String(formData.get("description") ?? "").trim();
  if (!workspaceId || name.length < 2 || name.length > 120 || period.length < 2 || period.length > 80 ||
      !validMoney(amountRaw) || !/^[A-Z]{3}$/.test(currency) || description.length > 1000) {
    redirect(pathFor(workspaceId, "?error=invalid_schedule"));
  }
  const { supabase, user, context } = await getContext(workspaceId, manageRoles);
  const resolvedCampus = campusId || (context.campuses.length === 1 ? context.campuses[0].id : "");
  const resolvedDivision = divisionId || (context.divisions.length === 1 ? context.divisions[0].id : "");
  if ((resolvedCampus && !context.campuses.some((x) => x.id === resolvedCampus)) ||
      (resolvedDivision && !context.divisions.some((x) => x.id === resolvedDivision))) {
    redirect(pathFor(workspaceId, "?error=invalid_scope"));
  }
  const { error } = await supabase.from("fee_schedules").insert({
    institution_id: context.institution_id, campus_id: resolvedCampus || null,
    division_id: resolvedDivision || null, name, billing_period: period,
    amount: Number(amountRaw), currency_code: currency, description: description || null,
    created_by: user.id,
  });
  if (error) redirect(pathFor(workspaceId, "?error=schedule_save_failed"));
  revalidatePath(pathFor(workspaceId));
  redirect(pathFor(workspaceId, "?created=schedule"));
}

export async function updateFeeScheduleStatus(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const scheduleId = String(formData.get("schedule_id") ?? "").trim();
  const status = String(formData.get("status") ?? "");
  if (!workspaceId || !scheduleId || !["active", "inactive", "archived"].includes(status)) redirect("/demo");
  const { supabase, context } = await getContext(workspaceId, manageRoles);
  const { error } = await supabase.from("fee_schedules").update({ status })
    .eq("id", scheduleId).eq("institution_id", context.institution_id);
  if (error) redirect(pathFor(workspaceId, "?error=schedule_update_failed"));
  revalidatePath(pathFor(workspaceId));
  redirect(pathFor(workspaceId, "?updated=schedule"));
}

export async function createFeeInvoice(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const studentId = String(formData.get("student_id") ?? "").trim();
  const scheduleId = String(formData.get("fee_schedule_id") ?? "").trim();
  const dueDate = String(formData.get("due_date") ?? "").trim();
  if (!workspaceId || !studentId || !scheduleId || !/^\d{4}-\d{2}-\d{2}$/.test(dueDate)) {
    redirect(pathFor(workspaceId, "?error=invalid_invoice"));
  }
  const { supabase, user, context } = await getContext(workspaceId, manageRoles);
  const [{ data: student }, { data: schedule }] = await Promise.all([
    supabase.from("students").select("id,campus_id,division_id").eq("id", studentId)
      .eq("institution_id", context.institution_id).maybeSingle(),
    supabase.from("fee_schedules").select("id,name,amount,currency_code,campus_id,division_id,status")
      .eq("id", scheduleId).eq("institution_id", context.institution_id).maybeSingle(),
  ]);
  if (!student || !schedule || schedule.status !== "active" ||
      (schedule.campus_id && schedule.campus_id !== student.campus_id) ||
      (schedule.division_id && schedule.division_id !== student.division_id)) {
    redirect(pathFor(workspaceId, "?error=invalid_invoice_scope"));
  }
  const { error } = await supabase.from("student_fee_invoices").insert({
    institution_id: context.institution_id, student_id: student.id,
    fee_schedule_id: schedule.id, campus_id: student.campus_id,
    division_id: student.division_id, description: schedule.name,
    amount_due: schedule.amount, currency_code: schedule.currency_code,
    due_date: dueDate, created_by: user.id,
  });
  if (error) redirect(pathFor(workspaceId, "?error=invoice_save_failed"));
  revalidatePath(pathFor(workspaceId));
  redirect(pathFor(workspaceId, "?created=invoice"));
}

export async function recordFeePayment(formData: FormData) {
  const workspaceId = String(formData.get("workspace_id") ?? "").trim();
  const invoiceId = String(formData.get("invoice_id") ?? "").trim();
  const amountRaw = String(formData.get("amount") ?? "").trim();
  const method = String(formData.get("payment_method") ?? "");
  const receivedOn = String(formData.get("received_on") ?? "").trim();
  const reference = String(formData.get("reference") ?? "").trim();
  const notes = String(formData.get("notes") ?? "").trim();
  if (!workspaceId || !invoiceId || !validMoney(amountRaw) || !methods.has(method) ||
      !/^\d{4}-\d{2}-\d{2}$/.test(receivedOn) || reference.length > 100 || notes.length > 500) {
    redirect(pathFor(workspaceId, "?error=invalid_payment"));
  }
  const { supabase, user, context } = await getContext(workspaceId, manageRoles);
  const { data: invoice } = await supabase.from("student_fee_invoices")
    .select("id,currency_code").eq("id", invoiceId)
    .eq("institution_id", context.institution_id).maybeSingle();
  if (!invoice) redirect(pathFor(workspaceId, "?error=invalid_invoice_scope"));
  const { error } = await supabase.from("fee_payments").insert({
    institution_id: context.institution_id, invoice_id: invoice.id,
    amount: Number(amountRaw), currency_code: invoice.currency_code,
    payment_method: method, received_on: receivedOn,
    reference: reference || null, notes: notes || null, recorded_by: user.id,
  });
  if (error) {
    const message = error.message.includes("payment_exceeds_balance")
      ? "That amount is greater than the invoice's remaining balance."
      : "The payment could not be recorded. Check the amount and try again.";
    redirect(pathFor(workspaceId, `?error=payment_failed&detail=${encodeURIComponent(message)}`));
  }
  revalidatePath(pathFor(workspaceId));
  redirect(pathFor(workspaceId, "?created=payment"));
}
