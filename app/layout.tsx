import type { Metadata } from "next";
import "./globals.css";
export const metadata: Metadata = { title: "Foresight Community", description: "Moderated chat, language-aware collaboration and creator teams" };
export default function RootLayout({ children }: Readonly<{children: React.ReactNode}>) { return <html lang="en"><body>{children}</body></html>; }
