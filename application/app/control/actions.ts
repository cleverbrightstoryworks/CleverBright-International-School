"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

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

  const { data: owner } = await supabase
    .from("platform_owners")
    .select("id")
    .eq("auth_user_id", user.id)
    .eq("status", "active")
    .maybeSingle();

  if (!owner) redirect("/portal");

  const { error } = await supabase.from("prospects").insert({
    school_name: schoolName,
    contact_name: contactName || null,
    email: email || null,
    phone: phone || null,
    notes: notes || null,
  });

  if (error) redirect("/control?error=save_failed");
  revalidatePath("/control");
  redirect("/control?created=1");
}
