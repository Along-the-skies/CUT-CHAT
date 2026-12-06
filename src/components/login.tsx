'use client';
import { useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { createClient } from '@/lib/supabase/client';
import { ArrowUpRight, LockKeyhole, Mail, MessageCircle, ShieldCheck, Sparkles } from 'lucide-react';

export function Login({ configured, initialMode = 'login' }: { configured: boolean; initialMode?: 'login' | 'register' | 'reset' }) {
  const router = useRouter();
  const [mode, setMode] = useState<'login' | 'register' | 'reset'>(initialMode);
  const [email, setEmail] = useState(''); const [password, setPassword] = useState(''); const [invite, setInvite] = useState('');
  const [status, setStatus] = useState(''); const [busy, setBusy] = useState(false);
  async function submit(e: React.FormEvent) {
    e.preventDefault(); if (!configured) return;
    setBusy(true); setStatus(''); const supabase = createClient();
    const result = mode === 'login'
      ? await supabase.auth.signInWithPassword({ email, password })
      : mode === 'register'
        ? await supabase.auth.signUp({ email, password, options: { emailRedirectTo: `${location.origin}/auth/callback`, data: { invitation_code: invite } } })
        : await supabase.auth.resetPasswordForEmail(email, { redirectTo: `${location.origin}/auth/callback?next=/reset-password` });
    setBusy(false);
    if (result.error) setStatus(result.error.message);
    else if (mode === 'register') setStatus('Check your inbox to verify your email. Your invite will be checked before access is granted.');
    else if (mode === 'reset') setStatus('If that email has an account, a reset link is on its way.');
    else router.push('/app');
  }
  return <main className="auth-page">
    <div className="auth-glow" />
    <section className="auth-card">
      <Link className="brand" href="/" aria-label="NEXUS home"><span className="brand-mark"><MessageCircle size={19} fill="currentColor" /></span><span>NEXUS</span><span className="brand-private">PRIVATE SPACE</span></Link>
      <div className="auth-intro"><div className="eyebrow"><Sparkles size={13} /> YOUR PEOPLE, CLOSER</div><h1>{mode === 'login' ? <>A little closer.<br/><em>A lot more private.</em></> : mode === 'register' ? <>Your invitation<br/><em>opens the door.</em></> : <>Back to your<br/><em>conversations.</em></>}</h1><p>A calm place for the conversations that matter, shared with only the people you trust.</p></div>
      <div className="auth-form-wrap">
        {!configured ? <div className="setup-note"><span className="setup-icon"><LockKeyhole size={18}/></span><div><strong>Almost ready</strong><p>Connect your Supabase project in <code>.env.local</code> to enable secure sign in and messaging.</p></div></div> : <form onSubmit={submit}>
          <label className="field-label" htmlFor="email">EMAIL ADDRESS</label><div className="input-wrap"><Mail size={17}/><input id="email" type="email" placeholder="you@example.com" autoComplete="email" required value={email} onChange={e=>setEmail(e.target.value)}/></div>
          {mode !== 'reset' && <><label className="field-label" htmlFor="password">PASSWORD</label><div className="input-wrap"><LockKeyhole size={17}/><input id="password" type="password" placeholder="At least 8 characters" minLength={8} autoComplete={mode==='login'?'current-password':'new-password'} required value={password} onChange={e=>setPassword(e.target.value)}/></div></>}
          {mode === 'register' && <><label className="field-label" htmlFor="invite">INVITATION CODE</label><div className="input-wrap"><ShieldCheck size={17}/><input id="invite" placeholder="Your private invite code" required value={invite} onChange={e=>setInvite(e.target.value)}/></div></>}
          {mode === 'login' && <button className="text-button forgot" type="button" onClick={()=>{setMode('reset');setStatus('');}}>Forgot password?</button>}
          <button className="primary-button" disabled={busy}>{busy?'One moment…':mode==='login'?'Sign in to NEXUS':mode==='register'?'Create your account':'Send reset link'}<ArrowUpRight size={17}/></button>
          {status && <p className="form-status" role="status">{status}</p>}
          <p className="auth-switch">{mode==='login'?<>New here? <button className="text-button" type="button" onClick={()=>{setMode('register');setStatus('');}}>Use an invitation</button></>:<>Already have an account? <button className="text-button" type="button" onClick={()=>{setMode('login');setStatus('');}}>Sign in</button></>}</p>
        </form>}
      </div>
      <div className="auth-footer"><span><span className="online-dot"/> Invite-only · Up to five members</span><span>Made for your inner circle</span></div>
    </section>
    <aside className="auth-side"><div className="orbit orbit-one"/><div className="orbit orbit-two"/><div className="side-content"><span className="side-pill"><span className="online-dot"/> A quieter kind of connection</span><div className="orbital-mark"><div className="orb-ring ring-a"/><div className="orb-ring ring-b"/><div className="orb-core"><MessageCircle size={34}/></div><span className="orb-dot dot-a"/><span className="orb-dot dot-b"/><span className="orb-dot dot-c"/></div><h2>Space for the<br/>conversations <em>that stay.</em></h2><p>No noise. No strangers. Just your circle, in sync.</p><div className="side-stats"><div><strong>05</strong><span>MEMBERS MAX</span></div><i/><div><strong>01</strong><span>PRIVATE CIRCLE</span></div><i/><div><strong>∞</strong><span>GOOD TALKS</span></div></div></div><div className="side-bottom"><span>PRIVATE BY DESIGN</span><span>EST. FOR YOUR CIRCLE</span></div></aside>
  </main>;
}

