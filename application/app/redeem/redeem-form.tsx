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
      <label htmlFor="demo_role">Your demonstration role</label>
      <select id="demo_role" name="demo_role" defaultValue="school_administrator">
        <option value="school_administrator">School administrator</option>
        <option value="proprietor">Proprietor</option>
        <option value="principal">Principal</option>
        <option value="teacher">Teacher</option>
        <option value="accountant">Accountant</option>
        <option value="admissions_officer">Admissions officer</option>
        <option value="parent">Parent</option>
        <option value="student">Student</option>
        <option value="librarian">Librarian</option>
      </select>
      <button type="submit" disabled={pending}>{pending ? "Validating access…" : "Verify email & join demo"} <span aria-hidden="true">→</span></button>
      {state.status === "error" && <p className="form-alert" role="alert">{state.message}</p>}
      {state.status === "sent" && <p className="form-success" role="status">{state.message} <strong>{state.email}</strong></p>}
    </form>
  );
}
