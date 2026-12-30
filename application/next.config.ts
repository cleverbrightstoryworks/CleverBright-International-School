import type { NextConfig } from "next";

const codespacesHost = "effective-computing-machine-964wqvv7p7gq2pq55-3000.app.github.dev";

const nextConfig: NextConfig = {
  poweredByHeader: false,
  devIndicators: false,
  reactStrictMode: true,
  allowedDevOrigins: [codespacesHost],
  experimental: {
    serverActions: {
      allowedOrigins: process.env.NODE_ENV === "development" ? [codespacesHost, "localhost:3000"] : [],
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
