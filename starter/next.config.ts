import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  cacheComponents: true,
  partialPrefetching: true,
  // Workshop VMs are reached via https://<vm>.<region>.cloudapp.azure.com:8443 (Caddy -> localhost:3000).
  allowedDevOrigins: ["**.cloudapp.azure.com"],
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
};

export default nextConfig;
