import { createClient } from "@/lib/supabase/server";
import { createProspect } from "./actions";
import DemoProvisionForm from "./demo-provision-form";
import DemoPackageManager from "./demo-package-manager";

type ControlPageProps = { searchParams: Promise<{ created?: string; revoked?: string; error?: string }> };

export default async function ControlPage({ searchParams }: ControlPageProps) {
  const params = await searchParams;
  const supabase = await createClient();
  const [{ count: prospectCount }, { count: workspaceCount }, { count: activeDemoCount }, { data: prospects }, { data: demoPackages }] = await Promise.all([
    supabase.from("prospects").select("*", { count: "exact", head: true }),
    supabase.from("demo_workspaces").select("*", { count: "exact", head: true }),
    supabase.from("demo_workspaces").select("*", { count: "exact", head: true }).eq("status", "active"),
    supabase.from("prospects").select("id, school_name, contact_name, email, phone, status, created_at").order("created_at", { ascending: false }).limit(30),
    supabase.rpc("list_demo_access_packages"),
  ]);
  const errorMessage = params.error === "invalid_email" ? "Enter a valid email address." :
    params.error === "invalid_school_name" ? "Enter a school name between 2 and 160 characters." :
    params.error === "invalid_input" ? "One or more fields are too long." :
    params.error === "save_failed" ? "The prospect could not be saved. Please try again." :
    params.error === "revoke_failed" ? "The access package could not be revoked." :
    params.error === "invalid_package" ? "The selected access package is invalid." : null;

  return (
    <section className="workspace-content">
      <p className="eyebrow">PLATFORM OWNER</p>
      <h1>Control centre.</h1>
      <p className="workspace-lead">Private operations for prospect access, demonstration workspaces and platform oversight.</p>
      <div className="metric-grid">
        <article className="metric-card"><span>PROSPECTS</span><strong>{prospectCount ?? 0}</strong></article>
        <article className="metric-card"><span>DEMO WORKSPACES</span><strong>{workspaceCount ?? 0}</strong></article>
        <article className="metric-card"><span>ACTIVE DEMOS</span><strong>{activeDemoCount ?? 0}</strong></article>
      </div>
      <div className="control-grid">
        <section className="control-panel">
          <p className="eyebrow">PROSPECT PIPELINE</p><h2>Add a school prospect</h2>
          <p className="panel-intro">Record a school before preparing its private demonstration workspace.</p>
          {params.created === "1" && <p className="form-success" role="status">Prospect saved successfully.</p>}
          {params.revoked === "1" && <p className="form-success" role="status">Demo access revoked.</p>}
          {errorMessage && <p className="form-alert" role="alert">{errorMessage}</p>}
          <form action={createProspect} className="prospect-form">
            <label htmlFor="school_name">School name *</label><input id="school_name" name="school_name" required minLength={2} maxLength={160} />
            <label htmlFor="contact_name">Contact person</label><input id="contact_name" name="contact_name" maxLength={120} />
            <label htmlFor="email">Email address</label><input id="email" name="email" type="email" maxLength={254} />
            <label htmlFor="phone">Phone number</label><input id="phone" name="phone" type="tel" maxLength={40} />
            <label htmlFor="notes">Internal notes</label><textarea id="notes" name="notes" rows={3} maxLength={2000} />
            <button type="submit">Save prospect <span aria-hidden="true">→</span></button>
          </form>
        </section>
        <section className="control-panel">
          <p className="eyebrow">RECENT RECORDS</p><h2>Prospect list</h2>
          {!prospects?.length ? <p className="empty-note">No prospects have been added yet.</p> : (
            <div className="prospect-list">{prospects.map((prospect) => (
              <article className="prospect-row" key={prospect.id}>
                <div><strong>{prospect.school_name}</strong><span>{prospect.contact_name || prospect.email || "No contact details yet"}</span></div>
                <span className="prospect-status">{prospect.status.replaceAll("_", " ")}</span>
              </article>
            ))}</div>
          )}
        </section>
      </div>
      <div className="demo-provision-wrap">
        <DemoProvisionForm prospects={(prospects ?? []).map((prospect) => ({ id: prospect.id, school_name: prospect.school_name }))} />
      </div>
      <div className="demo-provision-wrap">\n        <DemoPackageManager packages={(demoPackages ?? [])} />\n      </div>\n      <div className="notice"><strong>Private control plane</strong><p>Owner access is verified server-side against the platform owner registry. Prospect creation and demo provisioning are checked server-side and enforced in PostgreSQL. Every demo receives its own tenant. School users cannot access this area by changing a URL.</p></div>
    </section>
  );
}
