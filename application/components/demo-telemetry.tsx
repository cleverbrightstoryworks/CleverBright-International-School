"use client";

import { useEffect, useState } from "react";
import { createClient } from "@/lib/supabase/client";

export default function DemoTelemetry({ workspaceId }: { workspaceId: string }) {
  const [active, setActive] = useState(false);

  useEffect(() => {
    const supabase = createClient();
    let sessionId: string | null = null;
    let disposed = false;
    let starting = false;
    let interval: number | undefined;

    const startSession = async () => {
      if (starting || disposed) return;
      starting = true;
      const { data, error } = await supabase.rpc("start_demo_session", {
        p_workspace_id: workspaceId,
        p_application_key: "school-platform",
      });
      starting = false;
      if (error || !data) {
        setActive(false);
        return;
      }
      sessionId = data as string;
      if (disposed) {
        await supabase.rpc("end_demo_session", { p_session_id: sessionId });
        sessionId = null;
        return;
      }
      setActive(true);
    };

    const heartbeat = async () => {
      if (disposed) return;
      if (!sessionId) {
        await startSession();
        return;
      }
      const { error } = await supabase.rpc("record_demo_heartbeat", {
        p_session_id: sessionId,
        p_feature_key: window.location.pathname.slice(0, 120),
      });
      if (error) {
        sessionId = null;
        setActive(false);
        await startSession();
      }
    };

    interval = window.setInterval(() => void heartbeat(), 45_000);

    const endSession = async () => {
      if (!sessionId) return;
      const endingId = sessionId;
      sessionId = null;
      setActive(false);
      await supabase.rpc("end_demo_session", { p_session_id: endingId });
    };

    void startSession();
    window.addEventListener("pagehide", endSession);

    return () => {
      disposed = true;
      if (interval !== undefined) window.clearInterval(interval);
      window.removeEventListener("pagehide", endSession);
      void endSession();
    };
  }, [workspaceId]);

  return <span className={`demo-telemetry ${active ? "is-active" : ""}`} aria-live="polite">{active ? "DEMO SESSION ACTIVE" : "CONNECTING SECURE SESSION"}</span>;
}
