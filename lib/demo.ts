import { NextResponse } from 'next/server'

// The demo login is public on purpose, so it can look but not change anything.
// The database enforces the same rule: supabase/demo-read-only.sql.
export const DEMO_EMAIL = 'demo@tokenpay.app'

export function demoBlocked(email?: string | null) {
  if (email?.toLowerCase() !== DEMO_EMAIL) return null
  return NextResponse.json({ error: 'This demo is view-only. Sign up free to try it yourself.' }, { status: 403 })
}
