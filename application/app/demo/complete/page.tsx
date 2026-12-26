import Link from "next/link";
import { completeDemoEnrollment } from "@/app/redeem/actions";

type CompletePageProps = { searchParams: Promise<{ intent?: string }> };

export default async function CompleteDemoPage({ searchParams }: CompletePageProps) {
  const { intent } = await searchParams;
  if (!intent) return <main className="auth-shell"><section className="auth-card"><h1>Verification link unavailable.</h1><p>Request a new access link using your school code.</p><Link href="/redeem">Return to demo access</Link></section></main>;
  return (
    <main className="auth-shell">
      <section className="auth-card">
        <p className="eyebrow">EMAIL VERIFIED</p>
        <h1>Finish joining your school.</h1>
        <p className="auth-intro">Your email has been verified. Complete the one-time enrolment to link your account to the correct school workspace.</p>
        <form action={completeDemoEnrollment}>
          <input type="hidden" name="intent" value={intent} />
          <button type="submit">Complete secure enrolment <span aria-hidden="true">→</span></button>
        </form>
      </section>
    </main>
  );
}
