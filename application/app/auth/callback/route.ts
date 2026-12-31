import { NextResponse, type NextRequest } from "next/server";
import { createClient } from "@/lib/supabase/server";

export async function GET(request: NextRequest) {
  const requestUrl = new URL(request.url);
  const code = requestUrl.searchParams.get("code");
  const requestedNext = requestUrl.searchParams.get("next") ?? "/demo";
  let destination = new URL("/demo", requestUrl);

  try {
    const candidate = new URL(requestedNext, requestUrl);
    if (candidate.origin === requestUrl.origin && candidate.pathname === "/demo/complete") {
      destination = candidate;
    }
  } catch {
    // Invalid or external callback destinations always fall back to /demo.
  }

  if (!code) return NextResponse.redirect(new URL("/redeem?error=invalid_intent", requestUrl));

  const supabase = await createClient();
  const { error } = await supabase.auth.exchangeCodeForSession(code);
  if (error) return NextResponse.redirect(new URL("/redeem?error=enrolment_failed", requestUrl));

  return NextResponse.redirect(destination);
}
