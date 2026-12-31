import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import DemoTelemetry from "@/components/demo-telemetry";
import SecureWorkspaceMenu from "@/components/secure-workspace-menu";
import { createClient } from "@/lib/supabase/server";

type LayoutProps = { children: React.ReactNode; params: Promise<{ workspaceId: string }> };

export default async function DemoWorkspaceLayout({ children, params }: LayoutProps) {
  const { workspaceId } = await params;
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: workspaces } = await supabase.rpc("get_my_demo_workspaces");
  if (!(workspaces ?? []).some((workspace: { workspace_id: string }) => workspace.workspace_id === workspaceId)) notFound();

  return (
    <>
      <DemoTelemetry workspaceId={workspaceId} />
      <div className="secure-workspace-bar">
        <LinkBrand />
        <SecureWorkspaceMenu workspaceId={workspaceId} />
      </div>
      {children}
    </>
  );
}

function LinkBrand() {
  return (
    <Link className="secure-workspace-brand" href="/demo">
      <span className="secure-workspace-brand-mark">C</span>
      <span><strong>CLEVERBRIGHT</strong><small>SECURE SCHOOL WORKSPACE</small></span>
    </Link>
  );
}
