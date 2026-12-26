"use server";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

export async function signIn(formData: FormData) {
  const email = String(formData.get("email") ?? "").trim().toLowerCase();
  const password = String(formData.get("password") ?? "");
  if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || !password) redirect("/login?error=invalid_input");
  const supabase = await createClient();
  const { error } = await supabase.auth.signInWithPassword({ email, password });
  if (error) redirect("/login?error=sign_in_failed");

  const { data: { user } } = await supabase.auth.getUser();
  if (user) {
    const { data: owner } = await supabase
      .from("platform_owners")
      .select("id")
      .eq("auth_user_id", user.id)
      .eq("status", "active")
      .maybeSingle();
    if (owner) redirect("/control");
    const { data: demoWorkspaces } = await supabase.rpc("get_my_demo_workspaces");
    if (demoWorkspaces?.length) redirect("/demo");
  }

  redirect("/portal");
}
export async function signOut() {
  const supabase = await createClient();
  await supabase.auth.signOut();
  redirect("/login?message=signed_out");
}
