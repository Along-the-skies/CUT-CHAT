'use client';
import { useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { ArrowUpRight, LockKeyhole, MessageCircle } from 'lucide-react';
import { createClient } from '@/lib/supabase/client';

export function PasswordReset({ configured }: { configured: boolean }) {
  const router = useRouter(); const [password,setPassword]=useState('');const [status,setStatus]=useState('');const [busy,setBusy]=useState(false);
  async function submit(e:React.FormEvent){e.preventDefault();if(!configured)return;setBusy(true);const {error}=await createClient().auth.updateUser({password});setBusy(false);if(error)setStatus(error.message);else{setStatus('Your password has been updated.');window.setTimeout(()=>router.push('/login'),1000)}}
  return <main className="auth-page"><section className="auth-card"><Link className="brand" href="/"><span className="brand-mark"><MessageCircle size={19} fill="currentColor"/></span><span>NEXUS</span><span className="brand-private">PRIVATE SPACE</span></Link><div className="auth-intro"><div className="eyebrow">ACCOUNT RECOVERY</div><h1>Choose a<br/><em>new password.</em></h1><p>Use at least eight characters. Your account stays limited to the private circle.</p></div><div className="auth-form-wrap">{!configured?<div className="setup-note"><span className="setup-icon"><LockKeyhole size={18}/></span><div><strong>Almost ready</strong><p>Connect your Supabase project to update your password.</p></div></div>:<form onSubmit={submit}><label className="field-label" htmlFor="new-password">NEW PASSWORD</label><div className="input-wrap"><LockKeyhole size={17}/><input id="new-password" type="password" autoComplete="new-password" minLength={8} required value={password} onChange={e=>setPassword(e.target.value)}/></div><button className="primary-button" disabled={busy}>{busy?'Updating…':'Update password'}<ArrowUpRight size={17}/></button>{status&&<p className="form-status" role="status">{status}</p>}</form>}</div><div className="auth-footer"><span>Private by design</span><Link className="text-button" href="/login">Back to sign in</Link></div></section><aside className="auth-side"><div className="side-content"><span className="side-pill">Account recovery</span><div className="orbital-mark"><div className="orb-ring ring-a"/><div className="orb-ring ring-b"/><div className="orb-core"><LockKeyhole size={34}/></div></div><h2>Back to your<br/><em>private space.</em></h2><p>Update your password, then sign back in.</p></div></aside></main>;
}

