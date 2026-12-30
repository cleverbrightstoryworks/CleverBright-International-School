"use client";

import { useActionState } from "react";
import { requestDemoAccess, type RedeemState } from "./actions";

const initialState: RedeemState = { status: "idle" };

export default function RedeemForm() {
  const [state, action, pending] = useActionState(requestDemoAccess, initialState);
  return (
    <form action={action} className="auth-form redeem-form">
      <label htmlFor="access_code">School access code</label>
      <input id="access_code" name="access_code" autoComplete="off" required minLength={12} maxLength={80} placeholder="Paste the code you received" />
      <label htmlFor="display_name">Your name</label>
      <input id="display_name" name="display_name" required minLength={2} maxLength={100} autoComplete="name" />
      <label htmlFor="email">Email address</label>
      <input id="email" name="email" type="email" required maxLength={254} autoComplete="email" />
      <p className="auth-footnote">Your access role is assigned by the school platform administrator when the invitation is issued.</p>\n      <button type="submit" disabled={pending}>{pending ? "Validating access…" : "Verify email & join demo"} <span aria-hidden="true">→</span></button>
      {state.status === "error" && <p className="form-alert" role="alert">{state.message}</p>}
      {state.status === "sent" && <p className="form-success" role="status">{state.message} <strong>{state.email}</strong></p>}
    </form>
  );
}
