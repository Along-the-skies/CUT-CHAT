import { NextResponse, type NextRequest } from 'next/server';
import { createClient } from '@/lib/supabase/server';
export async function GET(request: NextRequest) {
  const code = request.nextUrl.searchParams.get('code');
  if (code) { const supabase = await createClient(); await supabase.auth.exchangeCodeForSession(code); }
  const requested = request.nextUrl.searchParams.get('next');
  const next = requested?.startsWith('/') && !requested.startsWith('//') ? requested : '/app';
  return NextResponse.redirect(new URL(next, request.url));
}

