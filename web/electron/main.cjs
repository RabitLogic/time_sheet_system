// Electron 主进程：加载打包后的 web 页面，并处理「导出 Excel」的另存为对话框。
const { app, BrowserWindow, dialog, ipcMain } = require('electron')
const path = require('node:path')
const fs = require('node:fs')

function createWindow() {
  const win = new BrowserWindow({
    width: 1120,
    height: 800,
    minWidth: 800,
    minHeight: 600,
    title: '外包人员工时记录',
    webPreferences: {
      preload: path.join(__dirname, 'preload.cjs'),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: false,
    },
  })
  win.removeMenu()
  win.loadFile(path.join(__dirname, '..', 'dist', 'index.html'))
}

// 渲染进程请求保存 xlsx：弹出「另存为」对话框并写入文件
ipcMain.handle('tss:save-xlsx', async (event, filename, data) => {
  const win = BrowserWindow.fromWebContents(event.sender)
  const result = await dialog.showSaveDialog(win, {
    title: '保存工时表',
    defaultPath: path.join(app.getPath('downloads'), filename),
    filters: [{ name: 'Excel 工作簿', extensions: ['xlsx'] }],
  })
  if (result.canceled || !result.filePath) {
    return { saved: false, canceled: true }
  }
  await fs.promises.writeFile(result.filePath, Buffer.from(data))
  return { saved: true, filePath: result.filePath }
})

// 渲染进程请求保存图片（水印打卡照片）：弹出「另存为」对话框并写入文件
ipcMain.handle('tss:save-file', async (event, filename, data) => {
  const win = BrowserWindow.fromWebContents(event.sender)
  const ext = path.extname(filename || '').replace('.', '') || 'jpg'
  const result = await dialog.showSaveDialog(win, {
    title: '保存打卡照片',
    defaultPath: path.join(app.getPath('downloads'), filename),
    filters: [{ name: '图片', extensions: [ext] }],
  })
  if (result.canceled || !result.filePath) {
    return { saved: false, canceled: true }
  }
  await fs.promises.writeFile(result.filePath, Buffer.from(data))
  return { saved: true, filePath: result.filePath }
})

app.whenReady().then(() => {
  createWindow()
  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow()
  })
})

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit()
})
