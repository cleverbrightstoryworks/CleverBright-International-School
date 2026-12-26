import Link from "next/link";
import { createClient } from "@/lib/supabase/server";

type DemoWorkspace = {
  workspace_id: string;
  institution_name: string;
  display_label: string;
  demo_role: string;
  expires_at: string;
  divisions: string[];
  campuses: string[];
};

export default async function DemoIndexPage() {
  const supabase = await createClient();
  const { data } = await supabase.rpc("get_my_demo_workspaces");
  const workspaces = (data ?? []) as DemoWorkspace[];
  return (
    <section className="workspace-content">
      <p className="eyebrow">YOUR PRIVATE DEMONSTRATIONS</p>
      <h1>Choose your school workspace.</h1>
      <p className="workspace-lead">Each access code connects your account to one school only. Other schools&apos; records and activity remain private.</p>
      <div className="demo-workspace-grid">
        {workspaces.map((workspace) => (
          <article className="demo-workspace-card" key={workspace.workspace_id}>
            <span className="workspace-kicker">SCHOOL WORKSPACE</span>
            <h2>{workspace.institution_name}</h2>
            <p>Signed in as {workspace.display_label} · {workspace.demo_role.replaceAll("_", " ")}</p>
            <div className="demo-chip-row">{workspace.divisions.map((division) => <span key={division}>{division}</span>)}</div>
            <small>{workspace.campuses.join(" · ") || "Campus setup pending"}</small>
            <small>Access expires {new Date(workspace.expires_at).toLocaleDateString("en-NG", { dateStyle: "medium" })}</small>
            <Link className="workspace-link" href={`/demo/${workspace.workspace_id}`}>Open school workspace <span aria-hidden="true">→</span></Link>
          </article>
        ))}
      </div>
      <p className="workspace-footnote">Need access to another school? Use that school&apos;s separate access code. Your existing school access will remain separate.</p>
    </section>
  );
}
