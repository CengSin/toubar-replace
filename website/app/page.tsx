import { Compatibility } from "@/components/compatibility";
import { Desktop } from "@/components/desktop";
import { Download } from "@/components/download";
import { Footer } from "@/components/footer";
import { Hero } from "@/components/hero";
import { How } from "@/components/how";
import { Nav } from "@/components/nav";
import { Workspace } from "@/components/workspace";

export default function Home() {
  return (
    <>
      <Nav />
      <main id="content" tabIndex={-1}>
        <Hero />
        <Workspace />
        <Desktop />
        <How />
        <Compatibility />
        <Download />
      </main>
      <Footer />
    </>
  );
}
