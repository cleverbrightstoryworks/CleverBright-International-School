"use server";

import { createHash, randomBytes } from "node:crypto";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

export type RedeemState = { status: "idle" | "error" | "sent"; message?: string; email?: string };

const allowedRoles = new Set([
  "proprietor", "school_administrator", "principal", "teacher",
  "accountant", "admissions_officer", "parent", "student", "librarian",
]);

function hash(value: string) {
  return createHash("sha256").update(value).digest("hex");
}

export async function requestDemoAccess(_previous: RedeemState, formData: FormData): Promise<RedeemState> {
  const code = String(formData.get("access_code") ?? "").trim().replace(/\s+/g, "").toUpperCase();
  const email = String(formData.get("email") ?? "").trim().toLowerCase();
  const displayLabel = String(formData.get("display_name") ?? "").trim();
  const role = String(formData.get("demo_role") ?? "school_administrator");

  if (code.length < 12 || code.length > 80 || !/^[A-Z0-9_-]+$/.test(code)) {
    return { status: "error", message: "Enter the complete access code supplied by the school." };
  }
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) {
    return { status: "error", message: "Enter a valid email address." };
  }
  if (displayLabel.length < 2 || displayLabel.length > 100 || !allowedRoles.has(role)) {
    return { status: "error", message: "Enter your name and choose a valid demonstration role." };
  }

  const supabase = await createClient();
  const intentToken = randomBytes(32).toString("base64url");
  const intentHash = hash(intentToken);
  const { error: requestError } = await supabase.rpc("request_demo_enrollment", {
    p_code_hash: hash(code),
    p_email: email,
    p_display_label: displayLabel,
    p_demo_role: role,
    p_intent_hash: intentHash,
  });

  if (requestError) {
    const message = requestError.message.includes("activation_limit_reached")
      ? "This demonstration has reached its allowed number of accounts."
      : requestError.message.includes("email_request_limit_reached")
        ? "Too many verification requests for this email. Wait a little and try again."
        : "The code could not be accepted. Check it with the person who issued it.";
    return { status: "error", message };
  }

  const { data: { user } } = await supabase.auth.getUser();
  if (user?.email_confirmed_at && user.email?.toLowerCase() === email) {
    const { error } = await supabase.rpc("complete_demo_enrollment", { p_intent_hash: intentHash });
    if (!error) redirect("/demo");
    return { status: "error", message: "Your account could not be linked. Request a fresh verification link or contact the person who issued the code." };
  }

  const requestHeaders = await headers();
  const configuredOrigin = process.env.NEXT_PUBLIC_SITE_URL;
  const forwardedHost = requestHeaders.get("x-forwarded-host") ?? requestHeaders.get("host");
  const forwardedProto = requestHeaders.get("x-forwarded-proto") ?? "https";
  const origin = configuredOrigin || (forwardedHost ? `${forwardedProto}://${forwardedHost}` : "http://localhost:3000");
  const nextPath = `/demo/complete?intent=${encodeURIComponent(intentToken)}`;
  const emailRedirectTo = `${origin.replace(/\/$/, "")}/auth/callback?next=${encodeURIComponent(nextPath)}`;

  const { error: emailError } = await supabase.auth.signInWithOtp({
    email,
    options: { emailRedirectTo, shouldCreateUser: true },
  });

  if (emailError) {
    return { status: "error", message: "The verification email could not be sent. Check the email settings and try again." };
  }
  return { status: "sent", email, message: "A secure verification link has been sent. Open it on this device to finish joining the school demonstration." };
}

export async function completeDemoEnrollment(formData: FormData) {
  const intentToken = String(formData.get("intent") ?? "").trim();
  if (!/^[A-Za-z0-9_-]{40,100}$/.test(intentToken)) redirect("/redeem?error=invalid_intent");
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { error } = await supabase.rpc("complete_demo_enrollment", { p_intent_hash: hash(intentToken) });
  if (error) redirect("/redeem?error=enrolment_failed");
  redirect("/demo");
}
