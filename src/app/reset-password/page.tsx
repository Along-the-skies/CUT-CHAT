import { PasswordReset } from '@/components/password-reset';
export default function ResetPasswordPage() { return <PasswordReset configured={!!(process.env.NEXT_PUBLIC_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY)} />; }

