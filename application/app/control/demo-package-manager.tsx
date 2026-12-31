"use client";

import { useActionState } from "react";
import { renewDemoPackage, revokeDemoPackage, setDemoAccessExpiry, type DemoRenewState, type DemoExpiryState } from "./actions";

type DemoPackage = {
  package_id: string;
  workspace_id: string;
  school_name: string;
  package_label: string;
  package_expires_at: string;
  activation_count: number;
  max_activations: number;
  max_concurrent_sessions: number;
  revoked_at: string | null;
  workspace_status: string;
  participant_count: number;
  active_minutes: number;
  last_activity_at: string | null;
};

const initialState: DemoRenewState = { status: "idle" };
const initialExpiryState: DemoExpiryState = { status: "idle" };

function toLocalDateTime(value: string): string {
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return "";
  const local = new Date(date.getTime() - date.getTimezoneOffset() * 60_000);
  return local.toISOString().slice(0, 16);
}

function PackageCard({ item }: { item: DemoPackage }) {
  const [state, action, pending] = useActionState(renewDemoPackage, initialState);
  const [expiryState, expiryAction, expiryPending] = useActionState(setDemoAccessExpiry, initialExpiryState);
  const revoked = Boolean(item.revoked_at);
  return (
    <article className="demo-package-card">
      <div className="demo-package-heading">
        <div><span className="workspace-kicker">{item.package_label}</span><h3>{item.school_name}</h3></div>
        <span className={`package-state ${revoked ? "is-revoked" : "is-active"}`}>{revoked ? "Revoked" : item.workspace_status}</span>
      </div>
      <div className="package-metrics">
        <div><span>ACTIVATIONS</span><strong>{item.activation_count}/{item.max_activations}</strong></div>
        <div><span>PARTICIPANTS</span><strong>{item.participant_count}</strong></div>
        <div><span>ACTIVE TIME</span><strong>{item.active_minutes} min</strong></div>
        <div><span>EXPIRES</span><strong>{new Date(item.package_expires_at).toLocaleDateString("en-NG")}</strong></div>
      </div>
      {item.last_activity_at && <small className="package-last-active">Last activity: {new Date(item.last_activity_at).toLocaleString("en-NG")}</small>}
      {!revoked && (
        <>
          <form action={expiryAction} className="package-renew-form" onSubmit={(event) => {
            const offset = event.currentTarget.elements.namedItem("timezone_offset");
            if (offset instanceof HTMLInputElement) offset.value = String(new Date().getTimezoneOffset());
          }}>
            <input type="hidden" name="package_id" value={item.package_id} />
            <input type="hidden" name="timezone_offset" value="0" />
            <label>Exact access expiry (your local time)
              <input name="expires_at" type="datetime-local" defaultValue={toLocalDateTime(item.package_expires_at)} required />
            </label>
            <button type="submit" disabled={expiryPending}>{expiryPending ? "Updating expiry…" : "Save exact expiry"}</button>
          </form>
          {expiryState.status === "error" && <p className="form-alert" role="alert">{expiryState.message}</p>}
          {expiryState.status === "success" && (
            <div className="issued-code" role="status">
              <strong>Expiry updated</strong>
              <p>{expiryState.message}</p>
              <small>New expiry: {expiryState.expiresAt ? new Date(expiryState.expiresAt).toLocaleString("en-NG") : "—"}</small>
            </div>
          )}
          <form action={action} className="package-renew-form">
            <input type="hidden" name="package_id" value={item.package_id} />
            <label>New package label<input name="package_label" defaultValue={item.package_label} minLength={2} maxLength={100} required /></label>
            <label>Extend for (days)<input name="duration_days" type="number" min="1" max="90" defaultValue="14" required /></label>
            <label>Account limit<input name="max_activations" type="number" min={Math.max(1, item.participant_count)} max="100" defaultValue={Math.max(item.max_activations, item.participant_count)} required /></label>
            <label>Concurrent sessions<input name="max_concurrent_sessions" type="number" min="1" max="50" defaultValue={item.max_concurrent_sessions} required /></label>
            <button type="submit" disabled={pending}>{pending ? "Renewing…" : "Renew & rotate access code"}</button>
          </form>
          {state.status === "error" && <p className="form-alert" role="alert">{state.message}</p>}
          {state.status === "success" && (
            <div className="issued-code">
              <strong>{state.schoolName} — replacement access code</strong>
              <code>{state.code}</code>
              <button type="button" onClick={() => navigator.clipboard.writeText(state.code ?? "")}>Copy new code</button>
              <p>{state.message}</p>
              <small>New expiry: {state.expiresAt ? new Date(state.expiresAt).toLocaleString("en-NG") : "—"}</small>
            </div>
          )}
          <form action={revokeDemoPackage} className="package-revoke-form">
            <input type="hidden" name="package_id" value={item.package_id} />
            <button type="submit">Revoke this code and its access</button>
          </form>
        </>
      )}
    </article>
  );
}

export default function DemoPackageManager({ packages }: { packages: DemoPackage[] }) {
  return (
    <section className="control-panel demo-package-manager">
      <p className="eyebrow">ACCESS OVERSIGHT</p>
      <h2>Demo packages & usage</h2>
      <p className="panel-intro">Review activations and usage, rotate expiring codes, or revoke access. Renewing carries active participants into the replacement package.</p>
      {!packages.length ? <p className="empty-note">No demo packages have been issued yet.</p> : (
        <div className="demo-package-list">{packages.map((item) => <PackageCard item={item} key={item.package_id} />)}</div>
      )}
    </section>
  );
}
