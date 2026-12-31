import { redirect } from "next/navigation";
import { signOut } from "@/app/auth/actions";
import { createClient } from "@/lib/supabase/server";

export default async function ControlLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: owner, error } = await supabase.from("platform_owners").select("id").eq("auth_user_id", user.id).eq("status", "active").maybeSingle();
  if (error || !owner) redirect("/portal");
  return <main className="workspace-shell"><header className="workspace-header"><strong>CLEVERBRIGHT <span>PRIVATE CONTROL CENTRE</span></strong><div className="workspace-user"><span>Owner access</span><form action={signOut}><button className="text-button">Sign out</button></form></div></header>{children}</main>;
}
