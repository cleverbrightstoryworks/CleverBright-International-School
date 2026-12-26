import { notFound, redirect } from "next/navigation";
import DemoTelemetry from "@/components/demo-telemetry";
import { createClient } from "@/lib/supabase/server";

type LayoutProps = { children: React.ReactNode; params: Promise<{ workspaceId: string }> };

export default async function DemoWorkspaceLayout({ children, params }: LayoutProps) {
  const { workspaceId } = await params;
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: workspaces } = await supabase.rpc("get_my_demo_workspaces");
  if (!(workspaces ?? []).some((workspace: { workspace_id: string }) => workspace.workspace_id === workspaceId)) notFound();
  return <><DemoTelemetry workspaceId={workspaceId} />{children}</>;
}
