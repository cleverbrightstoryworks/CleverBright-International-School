"use client";

import { useActionState } from "react";
import { createDemoPackage, type DemoProvisionState } from "./actions";

type ProspectOption = { id: string; school_name: string };
const initialState: DemoProvisionState = { status: "idle" };

export default function DemoProvisionForm({ prospects }: { prospects: ProspectOption[] }) {
  const [state, action, pending] = useActionState(createDemoPackage, initialState);
  return (
    <section className="control-panel demo-issue-panel">
      <p className="eyebrow">PRIVATE DEMO ACCESS</p>
      <h2>Issue a prospect access code</h2>
      <p className="panel-intro">Each code opens one isolated school workspace. The raw code is displayed once and is never saved in the database.</p>
      {prospects.length === 0 ? <p className="empty-note">Add a prospect first, then issue its demo access.</p> : (
        <form action={action} className="prospect-form">
          <label htmlFor="demo_prospect_id">Prospect *</label>
          <select id="demo_prospect_id" name="prospect_id" required defaultValue="">
            <option value="" disabled>Select a school prospect</option>
            {prospects.map((prospect) => <option key={prospect.id} value={prospect.id}>{prospect.school_name}</option>)}
          </select>
          <label htmlFor="demo_role">Access role</label>
          <select id="demo_role" name="demo_role" defaultValue="school_administrator">
            <option value="proprietor">Proprietor</option>
            <option value="school_administrator">School administrator</option>
            <option value="principal">Principal</option>
            <option value="teacher">Teacher</option>
            <option value="accountant">Accountant</option>
            <option value="admissions_officer">Admissions officer</option>
            <option value="parent">Parent</option>
            <option value="student">Student</option>
            <option value="librarian">Librarian</option>
          </select>
          <p className="panel-intro">The role is fixed to this package and cannot be changed by the recipient.</p>
          <label htmlFor="campus_scope">Campus access</label>
          <select id="campus_scope" name="campus_scope" defaultValue="ALL">
            <option value="ALL">All campuses</option>
            <option value="MAIN">Main Campus only</option>
          </select>
          <label htmlFor="division_scope">Division access</label>
          <select id="division_scope" name="division_scope" defaultValue="ALL">
            <option value="ALL">All divisions</option>
            <option value="NURSERY">Nursery only</option>
            <option value="PRIMARY">Primary only</option>
            <option value="SECONDARY">Secondary only</option>
          </select>
          <p className="panel-intro">Campus and division restrictions are enforced by database access policies. Renewal preserves the assigned scope.</p>
          <label htmlFor="package_label">Package label</label>
          <input id="package_label" name="package_label" defaultValue="School platform preview" minLength={2} maxLength={100} required />
          <div className="demo-limit-grid">
            <div><label htmlFor="duration_days">Duration (days)</label><input id="duration_days" name="duration_days" type="number" min="1" max="90" defaultValue="14" required /></div>
            <div><label htmlFor="max_activations">Allowed accounts</label><input id="max_activations" name="max_activations" type="number" min="1" max="100" defaultValue="10" required /></div>
            <div><label htmlFor="max_concurrent_sessions">Concurrent sessions</label><input id="max_concurrent_sessions" name="max_concurrent_sessions" type="number" min="1" max="50" defaultValue="5" required /></div>
          </div>
          <button type="submit" disabled={pending}>{pending ? "Creating secure workspace…" : "Create workspace & access code"} <span aria-hidden="true">→</span></button>
        </form>
      )}
      {state.status === "error" && <p className="form-alert" role="alert">{state.message}</p>}
      {state.status === "success" && (
        <div className="issued-code" role="status">
          <strong>{state.schoolName} — access code</strong>
          <code>{state.code}</code>
          <button type="button" onClick={() => navigator.clipboard.writeText(state.code ?? "")}>Copy access code</button>
          <p>{state.message}</p>
          <small>Expires: {state.expiresAt ? new Date(state.expiresAt).toLocaleString() : "—"}</small>
        </div>
      )}
    </section>
  );
}
