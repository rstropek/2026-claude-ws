import { getSessionCookie } from "better-auth/cookies";
import { type NextRequest, NextResponse } from "next/server";

// Optimistic check (cookie present?) so new pages are protected by default.
// Real validation happens in requireUser() (src/lib/session.ts).
export function proxy(request: NextRequest) {
  if (!getSessionCookie(request)) {
    return NextResponse.redirect(new URL("/login", request.url));
  }
  return NextResponse.next();
}

export const config = {
  // Everything except the login page, Next.js internals, and static files.
  matcher: ["/((?!login|_next/static|_next/image|favicon.ico).*)"],
};
