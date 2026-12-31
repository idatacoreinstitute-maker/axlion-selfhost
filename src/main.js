const { app, BrowserWindow } = require('electron');
const path = require('path');
const { createServer } = require('./server');

app.whenReady().then(() => {
  const server = createServer(app.getPath('userData'));
  server.listen(0, '127.0.0.1', () => {
    const port = server.address().port;
    const win = new BrowserWindow({ width: 1100, height: 800, title: 'Axlion Self-Host',
      webPreferences: { contextIsolation: true, nodeIntegration: false } });
    win.setMenuBarVisibility(false);
    win.loadURL(`http://127.0.0.1:${port}/`);
  });
});
app.on('window-all-closed', () => app.quit());
