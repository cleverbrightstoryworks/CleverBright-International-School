import Link from "next/link";
import RedeemForm from "./redeem-form";

type RedeemPageProps = { searchParams: Promise<{ error?: string }> };

export default async function RedeemPage({ searchParams }: RedeemPageProps) {
  const params = await searchParams;
  return (
    <main className="auth-shell">
      <Link className="auth-brand" href="/"><span className="brand-mark">CB</span><span><strong>CLEVERBRIGHT</strong><small>INTERNATIONAL SCHOOL</small></span></Link>
      <section className="auth-card">
        <p className="eyebrow">INVITED SCHOOL ACCESS</p>
        <h1>Enter your school demo.</h1>
        <p className="auth-intro">Use the private access code provided by the school. We verify your email before adding your account to that school&apos;s isolated workspace.</p>
        {params.error && <p className="form-alert" role="alert">{params.error === "enrolment_failed" ? "Your verification link may have expired or already been used. Request access again." : "The verification link is invalid. Start again with your school access code."}</p>}
        <RedeemForm />
        <p className="auth-footnote">The code controls which school workspace you can enter. It does not grant access to other schools or to the CleverBright owner control centre.</p>
      </section>
      <footer className="auth-footer"><Link href="/login">Already have an account? Sign in</Link><span>Private demonstration access</span></footer>
    </main>
  );
}
