import { redirect } from 'next/navigation';
import { createClient } from '@/lib/supabase/server';
import { Login } from '@/components/login';
export default async function Home() {
  if (process.env.NEXT_PUBLIC_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY) {
    const supabase = await createClient(); const { data } = await supabase.auth.getUser(); if (data.user) redirect('/app');
  }
  return <Login configured={!!(process.env.NEXT_PUBLIC_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY)} />;
}

