import { createClient } from "@/lib/supabase/server";

type InstitutionProfile = {
  id: string;
  institution_id: string;
  display_name: string;
  status: string;
  created_at: string;
};

type InstitutionRole = {
  institution_id: string;
  role: string;
  status: string;
  campus_id: string | null;
  division_id: string | null;
};

type InstitutionSummary = {
  id: string;
  name: string;
};

export default async function PortalPage() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return null;

  const { data: profileRows } = await supabase.rpc("get_my_institution_profiles");
  const profiles = (profileRows ?? []) as InstitutionProfile[];
  const institutionIds = profiles.map((profile) => profile.institution_id);

  const { data: institutionRows } = institutionIds.length
    ? await supabase.from("institutions").select("id, name").in("id", institutionIds)
    : { data: [] as InstitutionSummary[] };
  const institutions = (institutionRows ?? []) as InstitutionSummary[];

  const { data: assignmentRows } = profiles.length
    ? await supabase.rpc("get_my_institution_roles")
    : { data: [] as InstitutionRole[] };
  const assignments = (assignmentRows ?? []) as InstitutionRole[];

  return (
    <section className="workspace-content">
      <p className="eyebrow">YOUR SCHOOL ACCESS</p>
      <h1>Your workspaces.</h1>
      <p className="workspace-lead">Only institutions where your account has an active membership appear here.</p>
      <div className="workspace-list">
        {profiles.map((profile) => {
          const institution = institutions.find((item) => item.id === profile.institution_id);
          const roles = assignments.filter((item) => item.institution_id === profile.institution_id);
          return (
            <article className="workspace-card" key={profile.id}>
              <span className="workspace-kicker">INSTITUTION</span>
              <h2>{institution?.name ?? "School workspace"}</h2>
              <p>{profile.display_name}</p>
              <div className="role-list">
                {roles.map((assignment, index) => (
                  <span key={`${assignment.institution_id}-${assignment.role}-${index}`}>
                    {assignment.role.replaceAll("_", " ")}
                  </span>
                ))}
              </div>
              <small>Institution workspace is being prepared. Modules will appear when enabled by your administrator.</small>
            </article>
          );
        })}
      </div>
    </section>
  );
}
