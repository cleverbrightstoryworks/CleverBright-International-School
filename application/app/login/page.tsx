import Link from "next/link";
import { signIn } from "@/app/auth/actions";
type LoginPageProps = { searchParams: Promise<{ error?: string; message?: string }> };
export default async function LoginPage({ searchParams }: LoginPageProps) {
  const params = await searchParams;
  return (
    <main className="auth-shell">
      <Link className="auth-brand" href="/"><span className="brand-mark">CB</span><span><strong>CLEVERBRIGHT</strong><small>INTERNATIONAL SCHOOL</small></span></Link>
      <section className="auth-card">
        <p className="eyebrow">SECURE SCHOOL ACCESS</p><h1>Welcome back.</h1>
        <p className="auth-intro">Sign in with the account provided by your school administrator.</p>
        {params.error && <p className="form-alert" role="alert">We couldn&apos;t sign you in. Check your details or contact your school administrator.</p>}
        {params.message === "signed_out" && <p className="form-success" role="status">You have been signed out.</p>}
        <form action={signIn} className="auth-form">
          <label htmlFor="email">Email address</label><input id="email" name="email" type="email" autoComplete="username" required maxLength={254} />
          <label htmlFor="password">Password</label><input id="password" name="password" type="password" autoComplete="current-password" required />
          <button type="submit">Sign in <span aria-hidden="true">→</span></button>
        </form>
        <p className="auth-footnote">School accounts are issued by administrators. Demonstration accounts require a private school access code and verified email.</p><p className="auth-footnote"><Link href="/redeem">Have a school demo code? Redeem it here.</Link></p>
      </section>
      <footer className="auth-footer"><Link href="/">← Back to school overview</Link><span>Protected school platform</span></footer>
    </main>
  );
}
