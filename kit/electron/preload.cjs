// What the game page may ask the Windows app for (src/net/native.ts reads window.eldriaApp).
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('eldriaApp', {
  platform: 'windows',
  lan: {
    start: port => ipcRenderer.invoke('lan:start', port),
    send: text => ipcRenderer.send('lan:send', text),
    stop: () => ipcRenderer.send('lan:stop'),
    on: h => {
      ipcRenderer.on('lan:open', () => h.open());
      ipcRenderer.on('lan:data', (_e, text) => h.data(text));
      ipcRenderer.on('lan:close', () => h.close());
    },
  },
  update: {
    check: () => ipcRenderer.invoke('update:check'),
    download: async onProgress => {
      const f = (_e, pct) => onProgress(pct);
      ipcRenderer.on('update:progress', f);
      try { return await ipcRenderer.invoke('update:download'); } finally { ipcRenderer.removeListener('update:progress', f); }
    },
    install: () => ipcRenderer.send('update:install'),
  },
  quit: () => ipcRenderer.send('app:quit'),
});
