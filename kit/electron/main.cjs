// Valdrya for Windows: a window with the game in it (game/index.html, the one-file build from
// `npm run build:app`), plus the two things a page cannot do on its own:
// - a Wi-Fi room's server: a WebSocket server on this PC that one friend joins (lan:*);
// - updates: electron-updater reads the newest GitHub release of amagnata/eldria-downloads,
//   and the player picks when to download and install it (update:*).
// The page reaches both through preload.cjs.

const { app, BrowserWindow, ipcMain, shell, Menu } = require('electron');
const path = require('node:path');
const os = require('node:os');
const { WebSocketServer } = require('ws');
const { autoUpdater } = require('electron-updater');

// The game's save lives in this folder. It was named after the old productName (Eldria); the
// rename to Valdrya must not move it, or every player on Windows loses their game.
app.setPath('userData', path.join(app.getPath('appData'), 'Eldria'));

// Older graphics cards are on Chromium's list of ones to avoid, and the game would be drawn by the
// processor instead: very slow. It is drawn by the card anyway; if the card fails, Chromium falls back by itself.
app.commandLine.appendSwitch('ignore-gpu-blocklist');

let win = null;

function createWindow() {
  Menu.setApplicationMenu(null);
  win = new BrowserWindow({
    width: 1280, height: 720, minWidth: 640, minHeight: 360,
    backgroundColor: '#05060f', title: 'Valdrya', autoHideMenuBar: true,
    icon: path.join(__dirname, 'build', 'icon.png'),
    webPreferences: { preload: path.join(__dirname, 'preload.cjs'), contextIsolation: true, sandbox: true },
  });
  win.loadFile(path.join(__dirname, 'game', 'index.html'));
  // Links (the release page, a room link) open in the browser, not in the game's window.
  win.webContents.setWindowOpenHandler(({ url }) => { if (/^https?:/.test(url)) void shell.openExternal(url); return { action: 'deny' }; });
  // F11: full screen.
  win.webContents.on('before-input-event', (_e, input) => {
    if (input.type === 'keyDown' && input.key === 'F11') win.setFullScreen(!win.isFullScreen());
  });
}

// ---- Wi-Fi room server ------------------------------------------------------------------------
let wss = null, guest = null;

/** This PC's address on the local network (Wi-Fi or cable), '' when it has none. */
function lanAddress() {
  const found = [];
  for (const [name, list] of Object.entries(os.networkInterfaces())) {
    for (const a of list || []) {
      if (a.family !== 'IPv4' || a.internal) continue;
      const v = a.address;
      if (v.startsWith('169.254.')) continue; // no network handed out an address
      const priv = v.startsWith('192.168.') || v.startsWith('10.') || /^172\.(1[6-9]|2\d|3[01])\./.test(v);
      // Virtual adapters (VirtualBox, VMware, Hyper-V, WSL) are not the Wi-Fi the friend is on.
      const virt = /virtual|vmware|vbox|hyper-v|vethernet|wsl|docker|loopback/i.test(name);
      found.push({ v, score: (priv ? 4 : 0) + (virt ? 0 : 2) + (v.startsWith('192.168.') ? 1 : 0) });
    }
  }
  found.sort((a, b) => b.score - a.score);
  return found[0]?.v ?? '';
}

function stopServer() {
  try { guest?.close(); } catch { /* gone */ }
  guest = null;
  if (wss) { try { wss.close(); } catch { /* gone */ } wss = null; }
}

ipcMain.handle('lan:start', (_e, port) => new Promise((resolve, reject) => {
  stopServer();
  const ip = lanAddress();
  if (!ip) { resolve(''); return; }
  const server = new WebSocketServer({ port, host: '0.0.0.0' });
  server.on('listening', () => { wss = server; resolve(ip); });
  server.on('error', err => { if (wss !== server) reject(err); });
  server.on('connection', sock => {
    if (guest) { sock.close(1013, 'sala cheia'); return; } // two players per room
    guest = sock;
    win?.webContents.send('lan:open');
    sock.on('message', data => win?.webContents.send('lan:data', data.toString()));
    sock.on('close', () => { if (guest === sock) { guest = null; win?.webContents.send('lan:close'); } });
    sock.on('error', () => { /* close follows */ });
  });
}));
ipcMain.on('lan:send', (_e, text) => { if (guest && guest.readyState === 1) guest.send(text); });
ipcMain.on('lan:stop', () => stopServer());

// ---- Updates: found on start, downloaded and installed only when the player says so ---------
autoUpdater.autoDownload = false;
autoUpdater.autoInstallOnAppQuit = true;

ipcMain.handle('update:check', async () => {
  if (!app.isPackaged) return null;
  try {
    const r = await autoUpdater.checkForUpdates();
    if (!r || !r.isUpdateAvailable) return null;
    const notes = Array.isArray(r.updateInfo.releaseNotes) ? r.updateInfo.releaseNotes.map(n => n.note).join('\n') : (r.updateInfo.releaseNotes || '');
    return { version: r.updateInfo.version, notes: String(notes).replace(/<[^>]+>/g, '').trim() };
  } catch { return null; }
});
ipcMain.handle('update:download', async e => {
  const onProgress = p => e.sender.send('update:progress', p.percent);
  autoUpdater.on('download-progress', onProgress);
  try { await autoUpdater.downloadUpdate(); return true; } catch { return false; } finally { autoUpdater.off('download-progress', onProgress); }
});
ipcMain.on('update:install', () => { stopServer(); autoUpdater.quitAndInstall(false, true); });

app.whenReady().then(createWindow);
// "Fechar o jogo" in the pause card and on the title (the page saved first).
ipcMain.on('app:quit', () => { stopServer(); app.quit(); });
app.on('window-all-closed', () => { stopServer(); app.quit(); });
