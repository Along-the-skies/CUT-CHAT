import { redirect } from 'next/navigation';
import { createClient } from '@/lib/supabase/server';
import { Login } from '@/components/login';

type HomeProps = {
  searchParams: Promise<Record<string, string | string[] | undefined>>;
};

export default async function Home({ searchParams }: HomeProps) {
  const params = await searchParams;
  if (typeof params.code === 'string') {
    const callbackParams = new URLSearchParams();
    for (const [key, value] of Object.entries(params)) {
      if (typeof value === 'string') callbackParams.set(key, value);
      else value?.forEach((item) => callbackParams.append(key, item));
    }
    redirect(`/auth/callback?${callbackParams.toString()}`);
  }

  if (process.env.NEXT_PUBLIC_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY) {
    const supabase = await createClient(); const { data } = await supabase.auth.getUser(); if (data.user) redirect('/app');
  }
  return <Login configured={!!(process.env.NEXT_PUBLIC_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY)} />;
}

