import { redirect } from "next/navigation";
import { signOut } from "@/app/auth/actions";
import { createClient } from "@/lib/supabase/server";

export default async function DemoLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login?next=/demo");
  const { data: workspaces, error } = await supabase.rpc("get_my_demo_workspaces");
  if (error || !workspaces?.length) redirect("/redeem");
  return (
    <main className="workspace-shell demo-shell">
      <header className="workspace-header">
        <strong>CLEVERBRIGHT <span>SCHOOL DEMONSTRATION</span></strong>
        <div className="workspace-user"><span>{user.email}</span><form action={signOut}><button className="text-button">Sign out</button></form></div>
      </header>
      {children}
    </main>
  );
}
