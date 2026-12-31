"use client";

import { useState } from "react";

export default function PasswordField() {
  const [visible, setVisible] = useState(false);

  return (
    <div style={{ position: "relative", width: "100%" }}>
      <input
        id="password"
        name="password"
        type={visible ? "text" : "password"}
        autoComplete="current-password"
        required
        style={{ paddingRight: "76px" }}
      />
      <button
        type="button"
        onClick={() => setVisible((current) => !current)}
        aria-label={visible ? "Hide password" : "Show password"}
        aria-pressed={visible}
        style={{
          position: "absolute",
          top: "50%",
          right: "10px",
          transform: "translateY(-50%)",
          minHeight: "30px",
          padding: "0 7px",
          border: 0,
          borderRadius: "3px",
          background: "transparent",
          color: "#245c49",
          font: "inherit",
          fontSize: "11px",
          fontWeight: 700,
          cursor: "pointer",
        }}
      >
        {visible ? "Hide" : "Show"}
      </button>
    </div>
  );
}
