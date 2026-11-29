/** @type {import('next').NextConfig} */
const nextConfig = {
  // Emit a self-contained server (.next/standalone) that bundles only the
  // files it actually uses, so the Docker image ships without node_modules.
  output: 'standalone',
};

export default nextConfig;
