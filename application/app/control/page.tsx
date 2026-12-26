import { createClient } from "@/lib/supabase/server";
export default async function ControlPage() {
  const supabase = await createClient();
  const [{ count: prospectCount }, { count: workspaceCount }, { count: activeDemoCount }] = await Promise.all([
    supabase.from("prospects").select("*", { count: "exact", head: true }),
    supabase.from("demo_workspaces").select("*", { count: "exact", head: true }),
    supabase.from("demo_workspaces").select("*", { count: "exact", head: true }).eq("status", "active"),
  ]);
  return <section className="workspace-content"><p className="eyebrow">PLATFORM OWNER</p><h1>Control centre.</h1><p className="workspace-lead">Private operations for prospect access, demonstration workspaces and platform oversight.</p><div className="metric-grid"><article className="metric-card"><span>PROSPECTS</span><strong>{prospectCount ?? 0}</strong></article><article className="metric-card"><span>DEMO WORKSPACES</span><strong>{workspaceCount ?? 0}</strong></article><article className="metric-card"><span>ACTIVE DEMOS</span><strong>{activeDemoCount ?? 0}</strong></article></div><div className="notice"><strong>Control plane foundation</strong><p>Owner access is verified server-side against the platform owner registry. Prospect management, access-code issuance, revocation and usage analytics are the next modules. No school user can access this area by changing a URL.</p></div></section>;
}
