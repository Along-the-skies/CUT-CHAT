import { Login } from '@/components/login';
export default function RegisterPage() { return <Login configured={!!(process.env.NEXT_PUBLIC_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY)} initialMode="register" />; }

