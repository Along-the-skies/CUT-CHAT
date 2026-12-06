import type { Metadata } from 'next';
import './globals.css';
export const metadata: Metadata = { title: 'NEXUS — Private messaging', description: 'A quieter space for your closest connections.' };
export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) { return <html lang="en"><body>{children}</body></html>; }

