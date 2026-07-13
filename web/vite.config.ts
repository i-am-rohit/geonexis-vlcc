import { defineConfig, loadEnv } from "vite";
import react from "@vitejs/plugin-react";

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), "");
  const apiProxyTarget =
    env.VITE_API_PROXY_TARGET || `http://${env.GEONEXIS_API_HOST || "127.0.0.1"}:${env.GEONEXIS_API_PORT || "8000"}`;
  const webPort = Number(env.GEONEXIS_WEB_PORT || 3000);

  return {
    plugins: [react()],
    server: {
      port: webPort,
      host: true,
      proxy: {
        "/api": {
          target: apiProxyTarget,
          changeOrigin: true,
        },
        "/uploads": {
          target: apiProxyTarget,
          changeOrigin: true,
        },
      },
    },
  };
});
