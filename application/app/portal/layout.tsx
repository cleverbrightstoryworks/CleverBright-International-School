import { redirect } from "next/navigation";
import { signOut } from "@/app/auth/actions";
import { createClient } from "@/lib/supabase/server";

export default async function PortalLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: profiles, error } = await supabase.from("user_profiles").select("id").eq("auth_user_id", user.id).eq("status", "active");
  if (!profiles?.length) {
    const { data: demoWorkspaces } = await supabase.rpc("get_my_demo_workspaces");
    if (demoWorkspaces?.length) redirect("/demo");
  }
  if (error || !profiles?.length) {
    return <main className="workspace-shell"><header className="workspace-header"><strong>CLEVERBRIGHT <span>INTERNATIONAL SCHOOL</span></strong><form action={signOut}><button className="text-button">Sign out</button></form></header><section className="workspace-empty"><p className="eyebrow">ACCOUNT ACCESS</p><h1>No school workspace assigned.</h1><p>Your account is authenticated, but it has not been assigned an active school membership. Contact your school administrator.</p></section></main>;
  }
  return <main className="workspace-shell"><header className="workspace-header"><strong>CLEVERBRIGHT <span>INTERNATIONAL SCHOOL</span></strong><div className="workspace-user"><span>{user.email}</span><form action={signOut}><button className="text-button">Sign out</button></form></div></header>{children}</main>;
}
