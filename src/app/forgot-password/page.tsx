import { Login } from '@/components/login';
export default function ForgotPasswordPage() { return <Login configured={!!(process.env.NEXT_PUBLIC_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY)} initialMode="reset" />; }

