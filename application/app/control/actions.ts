"use server";

import { createHash, randomBytes } from "node:crypto";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

export type DemoProvisionState = { status: "idle" | "error" | "success"; message?: string; code?: string; schoolName?: string; expiresAt?: string };

export async function createProspect(formData: FormData) {
  const schoolName = String(formData.get("school_name") ?? "").trim();
  const contactName = String(formData.get("contact_name") ?? "").trim();
  const email = String(formData.get("email") ?? "").trim().toLowerCase();
  const phone = String(formData.get("phone") ?? "").trim();
  const notes = String(formData.get("notes") ?? "").trim();
  if (schoolName.length < 2 || schoolName.length > 160) redirect("/control?error=invalid_school_name");
  if (contactName.length > 120 || phone.length > 40 || notes.length > 2000) redirect("/control?error=invalid_input");
  if (email && (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email))) redirect("/control?error=invalid_email");
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: owner } = await supabase.from("platform_owners").select("id").eq("auth_user_id", user.id).eq("status", "active").maybeSingle();
  if (!owner) redirect("/portal");
  const { error } = await supabase.from("prospects").insert({ school_name: schoolName, contact_name: contactName || null, email: email || null, phone: phone || null, notes: notes || null });
  if (error) redirect("/control?error=save_failed");
  revalidatePath("/control");
  redirect("/control?created=1");
}

export async function createDemoPackage(_previousState: DemoProvisionState, formData: FormData): Promise<DemoProvisionState> {
  const prospectId = String(formData.get("prospect_id") ?? "").trim();
  const label = String(formData.get("package_label") ?? "Prospect preview").trim();
  const days = Number(formData.get("duration_days"));
  const activations = Number(formData.get("max_activations"));
  const concurrent = Number(formData.get("max_concurrent_sessions"));
  const demoRole = String(formData.get("demo_role") ?? "school_administrator");
  const campusCode = String(formData.get("campus_scope") ?? "ALL");
  const divisionCode = String(formData.get("division_scope") ?? "ALL");
  if (!prospectId || label.length < 2 || label.length > 100 ||
      !["proprietor", "school_administrator", "principal", "teacher", "accountant", "admissions_officer", "parent", "student", "librarian"].includes(demoRole) ||
      !["ALL", "MAIN"].includes(campusCode) || !["ALL", "NURSERY", "PRIMARY", "SECONDARY"].includes(divisionCode) ||
      !Number.isInteger(days) || days < 1 || days > 90 || !Number.isInteger(activations) || activations < 1 || activations > 100 ||
      !Number.isInteger(concurrent) || concurrent < 1 || concurrent > 50) {
    return { status: "error", message: "Check the prospect and limits. Duration must be 1–90 days." };
  }
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return { status: "error", message: "Your session has expired. Sign in again." };
  const { data: owner } = await supabase.from("platform_owners").select("id").eq("auth_user_id", user.id).eq("status", "active").maybeSingle();
  if (!owner) return { status: "error", message: "You are not authorised to issue demo access." };
  const { data: prospect, error: prospectError } = await supabase.from("prospects").select("id, school_name").eq("id", prospectId).maybeSingle();
  if (prospectError || !prospect) return { status: "error", message: "That prospect could not be found." };

  const rawCode = randomBytes(18).toString("base64url").toUpperCase();
  const codeHash = createHash("sha256").update(rawCode).digest("hex");
  const slugBase = prospect.school_name.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 42);
  const slug = (slugBase || "school") + "-" + randomBytes(4).toString("hex");
  const expiresAt = new Date(Date.now() + days * 24 * 60 * 60 * 1000).toISOString();
  const { error } = await supabase.rpc("provision_demo_workspace", {
    p_prospect_id: prospect.id, p_institution_slug: slug, p_code_hash: codeHash,
    p_package_label: label, p_expires_at: expiresAt,
    p_max_activations: activations, p_max_concurrent_sessions: concurrent,
    p_demo_role: demoRole,
    p_campus_code: campusCode === "ALL" ? null : campusCode,
    p_division_code: divisionCode === "ALL" ? null : divisionCode,
  });
  if (error) {
    const message = error.message.includes("prospect_already_has_workspace")
      ? "This prospect already has a demo workspace. Manage its existing package below to renew access, change its expiry or revoke access. Revoked packages cannot be reactivated."
      : "The demo workspace could not be created. Confirm the database migrations are applied, then try again.";
    return { status: "error", message };
  }
  revalidatePath("/control");
  return { status: "success", message: "Copy this code now; it will not be shown again.", code: rawCode, schoolName: prospect.school_name, expiresAt };
}

export type DemoRenewState = {
  status: "idle" | "error" | "success";
  message?: string;
  code?: string;
  schoolName?: string;
  expiresAt?: string;
};

export async function renewDemoPackage(_previous: DemoRenewState, formData: FormData): Promise<DemoRenewState> {
  const packageId = String(formData.get("package_id") ?? "").trim();
  const label = String(formData.get("package_label") ?? "School platform access").trim();
  const days = Number(formData.get("duration_days"));
  const activations = Number(formData.get("max_activations"));
  const concurrent = Number(formData.get("max_concurrent_sessions"));
  if (!packageId || label.length < 2 || label.length > 100 ||
      !Number.isInteger(days) || days < 1 || days > 90 ||
      !Number.isInteger(activations) || activations < 1 || activations > 100 ||
      !Number.isInteger(concurrent) || concurrent < 1 || concurrent > 50) {
    return { status: "error", message: "Check the package settings. Duration must be 1–90 days." };
  }

  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return { status: "error", message: "Your session has expired. Sign in again." };
  const { data: owner } = await supabase.from("platform_owners").select("id")
    .eq("auth_user_id", user.id).eq("status", "active").maybeSingle();
  if (!owner) return { status: "error", message: "You are not authorised to renew demo access." };

  const { data: packages } = await supabase.rpc("list_demo_access_packages");
  const current = (packages ?? []).find((item: { package_id: string }) => item.package_id === packageId);
  if (!current || current.revoked_at) return { status: "error", message: "This access package is unavailable or has already been revoked." };

  const rawCode = randomBytes(18).toString("base64url").toUpperCase();
  const codeHash = createHash("sha256").update(rawCode).digest("hex");
  const expiresAt = new Date(Date.now() + days * 24 * 60 * 60 * 1000).toISOString();
  const { error } = await supabase.rpc("renew_demo_access_package", {
    p_package_id: packageId,
    p_new_code_hash: codeHash,
    p_package_label: label,
    p_expires_at: expiresAt,
    p_max_activations: activations,
    p_max_concurrent_sessions: concurrent,
  });
  if (error) {
    const message = error.message.includes("activation_limit_below_current_usage")
      ? "The account limit cannot be lower than the number of currently active participants."
      : "The package could not be renewed. Refresh the page and try again.";
    return { status: "error", message };
  }

  revalidatePath("/control");
  return {
    status: "success",
    message: "The previous code has been disabled. Existing participants retain access; share this new code with additional participants. Copy it now—it will not be shown again.",
    code: rawCode,
    schoolName: current.school_name,
    expiresAt,
  };
}

export type DemoExpiryState = { status: "idle" | "error" | "success"; message?: string; expiresAt?: string };

export async function setDemoAccessExpiry(_previous: DemoExpiryState, formData: FormData): Promise<DemoExpiryState> {
  const packageId = String(formData.get("package_id") ?? "").trim();
  const localExpiry = String(formData.get("expires_at") ?? "").trim();
  const timezoneOffset = Number(formData.get("timezone_offset") ?? "0");
  if (!packageId || !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(localExpiry) ||
      !Number.isInteger(timezoneOffset) || timezoneOffset < -840 || timezoneOffset > 840) {
    return { status: "error", message: "Enter a valid expiry date and time." };
  }

  const localAsUtc = new Date(`${localExpiry}:00Z`).getTime();
  if (!Number.isFinite(localAsUtc)) return { status: "error", message: "Enter a valid expiry date and time." };
  const expiresAt = new Date(localAsUtc + timezoneOffset * 60_000).toISOString();

  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return { status: "error", message: "Your owner session has expired. Sign in again." };
  const { data: owner } = await supabase.from("platform_owners").select("id")
    .eq("auth_user_id", user.id).eq("status", "active").maybeSingle();
  if (!owner) return { status: "error", message: "You are not authorised to change demo expiry." };

  const { error } = await supabase.rpc("set_demo_access_expiry", {
    p_package_id: packageId,
    p_expires_at: expiresAt,
  });
  if (error) {
    const message = error.message.includes("revoked_package_cannot_be_reactivated")
      ? "This package was revoked. Issue a new package to restore access."
      : error.message.includes("workspace_unavailable")
        ? "This workspace is revoked or archived and cannot be reactivated by changing its expiry."
        : "The expiry could not be updated. Refresh the page and try again.";
    return { status: "error", message };
  }

  revalidatePath("/control");
  return {
    status: "success",
    message: "The package and workspace now share the new expiry. Existing access is checked against it immediately.",
    expiresAt,
  };
}

export async function revokeDemoPackage(formData: FormData) {
  const packageId = String(formData.get("package_id") ?? "").trim();
  if (!packageId) redirect("/control?error=invalid_package");
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: owner } = await supabase.from("platform_owners").select("id")
    .eq("auth_user_id", user.id).eq("status", "active").maybeSingle();
  if (!owner) redirect("/portal");
  const { error } = await supabase.rpc("revoke_demo_access_package", { p_package_id: packageId });
  if (error) redirect("/control?error=revoke_failed");
  revalidatePath("/control");
  redirect("/control?revoked=1");
}
