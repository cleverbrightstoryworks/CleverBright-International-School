import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { createFeeInvoice, createFeeSchedule, recordFeePayment, updateFeeScheduleStatus } from "@/app/demo/fees-actions";

type Props = { workspaceId: string; searchParams?: Promise<{ error?: string; detail?: string; created?: string; updated?: string }> };
type Context = {
  institution_id: string;
  participant_role: string;
  campuses: { id: string; name: string }[];
  divisions: { id: string; name: string }[];
};
type Schedule = {
  id: string; name: string; billing_period: string; amount: number; currency_code: string;
  campus_id: string | null; division_id: string | null; status: string; description: string | null;
};
type Student = { id: string; student_number: string; first_name: string; last_name: string; campus_id: string | null; division_id: string | null; status: string };
type Invoice = {
  id: string; invoice_number: string; student_id: string; description: string; amount_due: number;
  currency_code: string; due_date: string; campus_id: string | null; division_id: string | null; created_at: string;
};
type Payment = { id: string; invoice_id: string; amount: number; payment_method: string; received_on: string; reference: string | null };

const managers = ["proprietor", "school_administrator", "accountant"];
const readers = [...managers, "principal"];

function money(amount: number, currency: string) {
  try { return new Intl.NumberFormat("en", { style: "currency", currency, maximumFractionDigits: 2 }).format(amount); }
  catch { return `${currency} ${amount.toFixed(2)}`; }
}

export default async function FeesModule({ workspaceId, searchParams }: Props) {
  const params = searchParams ? await searchParams : {};
  const supabase = await createClient();
  const { data: contextRows, error: contextError } = await supabase.rpc("get_my_demo_workspace_context", { p_workspace_id: workspaceId });
  const context = ((contextRows ?? []) as Context[])[0];
  if (contextError || !context) notFound();
  const canRead = readers.includes(context.participant_role);
  if (!canRead) return <section className="workspace-content"><Link className="workspace-link" href={`/demo/${workspaceId}`}>← Back to school overview</Link><p className="eyebrow">ROLE-RESTRICTED AREA</p><h1>Finance records are restricted.</h1><p className="workspace-lead">Your assigned demonstration role does not include access to school finance records.</p></section>;

  const [{ data: scheduleRows, error: scheduleError }, { data: invoiceRows, error: invoiceError }, { data: studentRows }] = await Promise.all([
    supabase.from("fee_schedules").select("id,name,billing_period,amount,currency_code,campus_id,division_id,status,description")
      .eq("institution_id", context.institution_id).order("created_at", { ascending: false }).limit(100),
    supabase.from("student_fee_invoices").select("id,invoice_number,student_id,description,amount_due,currency_code,due_date,campus_id,division_id,created_at")
      .eq("institution_id", context.institution_id).order("created_at", { ascending: false }).limit(100),
    supabase.from("students").select("id,student_number,first_name,last_name,campus_id,division_id,status")
      .eq("institution_id", context.institution_id).order("last_name").limit(200),
  ]);
  const schedules = (scheduleRows ?? []) as Schedule[];
  const invoices = (invoiceRows ?? []) as Invoice[];
  const students = (studentRows ?? []) as Student[];
  const invoiceIds = invoices.map((item) => item.id);
  const { data: paymentRows, error: paymentError } = invoiceIds.length
    ? await supabase.from("fee_payments").select("id,invoice_id,amount,payment_method,received_on,reference")
        .eq("institution_id", context.institution_id).in("invoice_id", invoiceIds).order("received_on", { ascending: false }).limit(500)
    : { data: [], error: null };
  const payments = (paymentRows ?? []) as Payment[];
  const summaryCurrency = invoices[0]?.currency_code || schedules[0]?.currency_code || "NGN";
  const summaryInvoices = invoices.filter((invoice) => invoice.currency_code === summaryCurrency);
  const summaryInvoiceIds = new Set(summaryInvoices.map((invoice) => invoice.id));
  const totalBilled = summaryInvoices.reduce((sum, invoice) => sum + Number(invoice.amount_due), 0);
  const totalPaid = payments.filter((payment) => summaryInvoiceIds.has(payment.invoice_id)).reduce((sum, payment) => sum + Number(payment.amount), 0);
  const outstanding = summaryInvoices.reduce((sum, invoice) => sum + Math.max(0, Number(invoice.amount_due) - payments.filter((p) => p.invoice_id === invoice.id).reduce((paid, p) => paid + Number(p.amount), 0)), 0);
  const canManage = managers.includes(context.participant_role);
  const availableStudents = students.filter((student) => student.status !== "withdrawn" && student.status !== "graduated");
  const activeSchedules = schedules.filter((schedule) => schedule.status === "active");
  const errorMessage = params.error === "invalid_schedule" ? "Check the fee schedule details and amount." :
    params.error === "invalid_scope" ? "Choose a campus or division within this access package." :
    params.error === "schedule_save_failed" ? "The fee schedule could not be saved." :
    params.error === "schedule_update_failed" ? "The fee schedule status could not be updated." :
    params.error === "invalid_invoice" ? "Choose a student, fee schedule and valid due date." :
    params.error === "invalid_invoice_scope" ? "That student and fee schedule do not share an allowed school scope." :
    params.error === "invoice_save_failed" ? "The invoice could not be created." :
    params.error === "invalid_payment" ? "Check the payment amount, method and date." :
    params.error === "payment_failed" ? (params.detail || "The payment could not be recorded.") :
    params.error === "not_authorized" ? "Your role does not permit that finance action." : null;

  return (
    <section className="workspace-content students-module fees-module">
      <Link className="workspace-link" href={`/demo/${workspaceId}`}>← Back to school overview</Link>
      <p className="eyebrow">FEES & FINANCE · LIVE DEMO WORKFLOW</p>
      <h1>School accounts.</h1>
      <p className="workspace-lead">Set up fee schedules, issue student invoices and record payments against each account. All amounts and records here are for demonstration purposes.</p>
      {params.created === "schedule" && <p className="form-success" role="status">Fee schedule created.</p>}
      {params.created === "invoice" && <p className="form-success" role="status">Student invoice created.</p>}
      {params.created === "payment" && <p className="form-success" role="status">Payment recorded.</p>}
      {params.updated === "schedule" && <p className="form-success" role="status">Fee schedule updated.</p>}
      {errorMessage && <p className="form-alert" role="alert">{errorMessage}</p>}
      {(scheduleError || invoiceError || paymentError) && <p className="form-alert" role="alert">Some finance records could not be loaded. Check the database migration and access policies.</p>}
      <div className="admissions-summary">
        <div><span>INVOICES</span><strong>{invoices.length}</strong></div>
        <div><span>TOTAL BILLED</span><strong>{money(totalBilled, summaryCurrency)}</strong></div>
        <div><span>PAYMENTS RECORDED</span><strong>{money(totalPaid, summaryCurrency)}</strong></div>
        <div><span>OUTSTANDING</span><strong>{money(outstanding, summaryCurrency)}</strong></div>
      </div>

      {canManage && <div className="admissions-layout">
        <section className="control-panel">
          <p className="eyebrow">FEE CONFIGURATION</p><h2>Create fee schedule</h2>
          <form action={createFeeSchedule} className="prospect-form">
            <input type="hidden" name="workspace_id" value={workspaceId} />
            <label>Schedule name<input name="name" required minLength={2} maxLength={120} placeholder="e.g. Tuition fee" /></label>
            <label>Billing period<input name="billing_period" required maxLength={80} placeholder="e.g. 2026/2027 · First term" /></label>
            <div className="admissions-field-row">
              <label>Amount<input name="amount" type="number" min="0.01" step="0.01" required /></label>
              <label>Currency<input name="currency_code" defaultValue="NGN" minLength={3} maxLength={3} required /></label>
            </div>
            <div className="admissions-field-row">
              <label>Campus<select name="campus_id" defaultValue=""><option value="">All permitted campuses</option>{context.campuses.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}</select></label>
              <label>Division<select name="division_id" defaultValue=""><option value="">All permitted divisions</option>{context.divisions.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}</select></label>
            </div>
            <label>Description<textarea name="description" rows={2} maxLength={1000} /></label>
            <button type="submit">Save fee schedule <span aria-hidden="true">→</span></button>
          </form>
        </section>
        <section className="control-panel">
          <p className="eyebrow">STUDENT BILLING</p><h2>Issue an invoice</h2>
          <form action={createFeeInvoice} className="prospect-form">
            <input type="hidden" name="workspace_id" value={workspaceId} />
            <label>Student<select name="student_id" required defaultValue=""><option value="">Choose a student</option>{availableStudents.map((student) => <option key={student.id} value={student.id}>{student.student_number} · {student.first_name} {student.last_name}</option>)}</select></label>
            <label>Active fee schedule<select name="fee_schedule_id" required defaultValue=""><option value="">Choose a schedule</option>{activeSchedules.map((schedule) => <option key={schedule.id} value={schedule.id}>{schedule.name} · {schedule.billing_period} · {money(Number(schedule.amount), schedule.currency_code)}</option>)}</select></label>
            <label>Due date<input name="due_date" type="date" required /></label>
            <button type="submit" disabled={!availableStudents.length || !activeSchedules.length}>Create student invoice <span aria-hidden="true">→</span></button>
          </form>
          {!availableStudents.length && <p className="empty-note">Create a student record before issuing an invoice.</p>}
          {!activeSchedules.length && <p className="empty-note">Create an active fee schedule first.</p>}
        </section>
      </div>}

      <section className="control-panel">
        <p className="eyebrow">FEE SCHEDULES</p><h2>Configured charges</h2>
        {!schedules.length ? <p className="empty-note">No fee schedules have been configured.</p> : <div className="admissions-list">
          {schedules.map((schedule) => <article className="admission-row" key={schedule.id}>
            <div className="admission-row-top"><div><span className="workspace-kicker">{schedule.billing_period}</span><h3>{schedule.name}</h3><p>{money(Number(schedule.amount), schedule.currency_code)} · {context.campuses.find((x) => x.id === schedule.campus_id)?.name || "All campuses"} · {context.divisions.find((x) => x.id === schedule.division_id)?.name || "All divisions"}</p></div><span className="admission-status">{schedule.status}</span></div>
            {schedule.description && <p>{schedule.description}</p>}
            {canManage && <form action={updateFeeScheduleStatus} className="admission-status-form"><input type="hidden" name="workspace_id" value={workspaceId} /><input type="hidden" name="schedule_id" value={schedule.id} /><label>Schedule status<select name="status" defaultValue={schedule.status}><option value="active">Active</option><option value="inactive">Inactive</option><option value="archived">Archived</option></select></label><button type="submit">Update</button></form>}
          </article>)}
        </div>}
      </section>

      <section className="control-panel">
        <p className="eyebrow">INVOICE REGISTER</p><h2>Student invoices</h2>
        {!invoices.length ? <p className="empty-note">No invoices have been issued yet.</p> : <div className="admissions-list">
          {invoices.map((invoice) => {
            const student = students.find((item) => item.id === invoice.student_id);
            const invoicePayments = payments.filter((item) => item.invoice_id === invoice.id);
            const paid = invoicePayments.reduce((sum, item) => sum + Number(item.amount), 0);
            const balance = Math.max(0, Number(invoice.amount_due) - paid);
            const status = balance === 0 ? "paid" : paid > 0 ? "part-paid" : new Date(invoice.due_date + "T23:59:59") < new Date() ? "overdue" : "unpaid";
            return <article className="admission-row" key={invoice.id}>
              <div className="admission-row-top"><div><span className="workspace-kicker">{invoice.invoice_number}</span><h3>{student ? `${student.first_name} ${student.last_name}` : "Student record"}</h3><p>{student?.student_number || "Student ID unavailable"} · {invoice.description}</p></div><span className="admission-status">{status}</span></div>
              <div className="admission-row-meta"><span>Due {new Date(invoice.due_date + "T12:00:00").toLocaleDateString("en-NG")}</span><span>Billed {money(Number(invoice.amount_due), invoice.currency_code)}</span><span>Paid {money(paid, invoice.currency_code)}</span><strong>Balance {money(balance, invoice.currency_code)}</strong></div>
              {invoicePayments.map((payment) => <p className="workspace-footnote" key={payment.id}>Payment · {money(Number(payment.amount), invoice.currency_code)} · {payment.payment_method.replace("_", " ")} · {new Date(payment.received_on + "T12:00:00").toLocaleDateString("en-NG")}{payment.reference ? ` · Ref: ${payment.reference}` : ""}</p>)}
              {canManage && balance > 0 && <form action={recordFeePayment} className="prospect-form fee-payment-form"><input type="hidden" name="workspace_id" value={workspaceId} /><input type="hidden" name="invoice_id" value={invoice.id} /><p className="workspace-kicker">RECORD A PAYMENT</p><div className="admissions-field-row"><label>Amount<input name="amount" type="number" min="0.01" max={balance.toFixed(2)} step="0.01" required /></label><label>Received on<input name="received_on" type="date" defaultValue={new Date().toISOString().slice(0, 10)} required /></label></div><div className="admissions-field-row"><label>Method<select name="payment_method" defaultValue="bank_transfer"><option value="cash">Cash</option><option value="bank_transfer">Bank transfer</option><option value="pos">POS</option><option value="cheque">Cheque</option><option value="other">Other</option></select></label><label>Reference<input name="reference" maxLength={100} /></label></div><label>Notes<textarea name="notes" rows={2} maxLength={500} /></label><button type="submit">Record payment</button></form>}
            </article>;
          })}
        </div>}
      </section>
      <p className="workspace-footnote">Demonstration finance workspace only. Use fictional learner records and sample transactions. No real payments are processed, and no card or bank-account credentials are collected or stored.</p>
    </section>
  );
}
