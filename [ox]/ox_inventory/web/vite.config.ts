import { defineConfig, type Plugin } from 'vite';
import react from '@vitejs/plugin-react';
const previewImages: Plugin = {
    name: 'inventory-preview-images',
    apply: 'serve',
    configureServer(server) {
        server.middlewares.use((request, _, next) => {
            const prefix = '/__inventory_image/';
            if (request.url?.startsWith(prefix))
                request.url = '/images/' + request.url.slice(prefix.length);
            next();
        });
    },
};
export default defineConfig({
    plugins: [react(), previewImages],
    base: './',
    publicDir: false,
    build: {
        outDir: 'build',
        target: 'esnext',
    },
    define: {
        'process.env': {},
    },
    esbuild: {
        logOverride: { 'this-is-undefined-in-esm': 'silent' },
    },
});
