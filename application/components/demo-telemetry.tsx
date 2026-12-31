"use client";

import { useEffect, useRef, useState } from "react";
import { usePathname } from "next/navigation";
import { createClient } from "@/lib/supabase/client";

export default function DemoTelemetry({ workspaceId }: { workspaceId: string }) {
  const [active, setActive] = useState(false);
  const sessionRef = useRef<string | null>(null);
  const pathname = usePathname();

  useEffect(() => {
    const supabase = createClient();
    let disposed = false;
    let starting = false;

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
      sessionRef.current = data as string;
      if (disposed) {
        await supabase.rpc("end_demo_session", { p_session_id: data as string });
        sessionRef.current = null;
        return;
      }
      setActive(true);
      await supabase.rpc("record_demo_page_view", {
        p_session_id: data as string,
        p_feature_key: window.location.pathname.slice(0, 120),
      });
    };

    const heartbeat = async () => {
      if (disposed) return;
      const sessionId = sessionRef.current;
      if (!sessionId) {
        await startSession();
        return;
      }
      const { error } = await supabase.rpc("record_demo_heartbeat", {
        p_session_id: sessionId,
        p_feature_key: window.location.pathname.slice(0, 120),
      });
      if (error) {
        sessionRef.current = null;
        setActive(false);
        await startSession();
      }
    };

    const endSession = async () => {
      const sessionId = sessionRef.current;
      if (!sessionId) return;
      sessionRef.current = null;
      setActive(false);
      await supabase.rpc("end_demo_session", { p_session_id: sessionId });
    };

    const interval = window.setInterval(() => void heartbeat(), 45_000);
    void startSession();
    window.addEventListener("pagehide", endSession);

    return () => {
      disposed = true;
      window.clearInterval(interval);
      window.removeEventListener("pagehide", endSession);
      void endSession();
    };
  }, [workspaceId]);

  useEffect(() => {
    const sessionId = sessionRef.current;
    if (!sessionId) return;
    const supabase = createClient();
    void supabase.rpc("record_demo_page_view", {
      p_session_id: sessionId,
      p_feature_key: pathname.slice(0, 120),
    });
  }, [pathname, workspaceId]);

  return <span className={`demo-telemetry ${active ? "is-active" : ""}`} aria-live="polite">{active ? "DEMO SESSION ACTIVE" : "CONNECTING SECURE SESSION"}</span>;
}
