import type { NextConfig } from "next";

// Codespaces assigns a forwarded hostname to each codespace/port. Do not
// pin this configuration to one codespace name: it changes when the
// environment is recreated and GitHub may change its forwarding domain.
const codespacesDevOrigin = "*.app.github.dev";

const nextConfig: NextConfig = {
  poweredByHeader: false,
  devIndicators: false,
  reactStrictMode: true,
  allowedDevOrigins: [codespacesDevOrigin],
  experimental: {
    serverActions: {
      allowedOrigins:
        process.env.NODE_ENV === "development"
          ? [codespacesDevOrigin, "localhost:3000"]
          : [],
    },
  },
  images: {
    remotePatterns: [
      { protocol: "https", hostname: "raw.githubusercontent.com", pathname: "/cleverbrightstoryworks/CleverBright-International-School/**" },
      { protocol: "https", hostname: "images.unsplash.com", pathname: "/**" },
    ],
    formats: ["image/avif", "image/webp"],
  },
};

export default nextConfig;
