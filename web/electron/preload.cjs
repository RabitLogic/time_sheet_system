// 预加载脚本：以安全方式（contextIsolation）向渲染进程暴露「保存 xlsx」能力。
const { contextBridge, ipcRenderer } = require('electron')

contextBridge.exposeInMainWorld('tssSave', {
  saveXlsx: (filename, data) => ipcRenderer.invoke('tss:save-xlsx', filename, data),
  saveFile: (filename, data) => ipcRenderer.invoke('tss:save-file', filename, data),
})
