import { HolidayControls } from "./holiday-controls";
import Link from "next/link";
import { currentViewer } from "@/lib/auth";
import { SiteNavigation } from "@/components/site-navigation";
import { ThemeSelect } from "@/components/theme-provider";

export async function SiteHeader() {
  const viewer = await currentViewer();
  return (
    <header className="site-header season-header">
      <div className="site-shell site-header-row">
        <Link prefetch={false} className="site-brand" href="/" aria-label="Crabrix home">
          <span className="site-mark" aria-hidden="true"><img src="/brand/crabrix-mark.png" width="35" height="35" alt="" /></span>
          <span>Crabrix</span>
        </Link>
        <SiteNavigation />
        <div className="site-header-tools">
          <ThemeSelect />
          <HolidayControls />
          {viewer ? <Link prefetch={false} className="site-account" href="/account/">Account</Link> : null}
        </div>
      </div>
    </header>
  );
}
