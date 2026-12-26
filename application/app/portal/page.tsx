import { createClient } from "@/lib/supabase/server";
export default async function PortalPage() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return null;
  const { data: profiles } = await supabase.from("user_profiles").select("id, institution_id, display_name").eq("auth_user_id", user.id).eq("status", "active");
  const institutionIds = (profiles ?? []).map((profile) => profile.institution_id);
  const { data: institutions } = institutionIds.length ? await supabase.from("institutions").select("id, name").in("id", institutionIds) : { data: [] };
  const { data: assignments } = profiles?.length ? await supabase.from("role_assignments").select("institution_id, role").in("user_profile_id", profiles.map((profile) => profile.id)).eq("status", "active") : { data: [] };
  return <section className="workspace-content"><p className="eyebrow">YOUR SCHOOL ACCESS</p><h1>Your workspaces.</h1><p className="workspace-lead">Only institutions where your account has an active membership appear here.</p><div className="workspace-list">{(profiles ?? []).map((profile) => { const institution = institutions?.find((item) => item.id === profile.institution_id); const roles = assignments?.filter((item) => item.institution_id === profile.institution_id) ?? []; return <article className="workspace-card" key={profile.id}><span className="workspace-kicker">INSTITUTION</span><h2>{institution?.name ?? "School workspace"}</h2><p>{profile.display_name}</p><div className="role-list">{roles.map((assignment, index) => <span key={index}>{assignment.role.replaceAll("_", " ")}</span>)}</div><small>Institution workspace is being prepared. Modules will appear when enabled by your administrator.</small></article>; })}</div></section>;
}
