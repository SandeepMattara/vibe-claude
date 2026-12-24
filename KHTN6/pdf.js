// ======== LƯU PDF XUỐNG MÁY (html2pdf, tải khi cần) ========
const HTML2PDF_URL = 'https://cdnjs.cloudflare.com/ajax/libs/html2pdf.js/0.10.1/html2pdf.bundle.min.js';
const JSZIP_URL = 'https://cdnjs.cloudflare.com/ajax/libs/jszip/3.10.1/jszip.min.js';

function loadScriptOnce(url, globalName) {
  if (window[globalName]) return Promise.resolve();
  return new Promise((resolve, reject) => {
    const s = document.createElement('script');
    s.src = url; s.onload = resolve;
    s.onerror = () => reject(new Error('Không tải được thư viện tạo PDF. Kiểm tra kết nối mạng.'));
    document.head.appendChild(s);
  });
}

const safeName = n => String(n).replace(/[\\/:*?"<>|]+/g, '-').replace(/\s+/g, ' ').trim().slice(0, 120);

async function htmlToPdfBlob(html) {
  await loadScriptOnce(HTML2PDF_URL, 'html2pdf');
  // Đưa chuỗi HTML cho html2pdf tự dựng (dựng phần tử ngoài màn hình thì ra trang trắng)
  return html2pdf().set({
    margin: [12, 12, 12, 12],
    image: { type: 'jpeg', quality: 0.9 },
    html2canvas: { scale: 2, backgroundColor: '#ffffff' },
    jsPDF: { unit: 'mm', format: 'a4', orientation: 'portrait' },
    pagebreak: { mode: ['css', 'avoid-all'] },
  }).from(`<div class="pdf-doc">${html}</div>`, 'string').outputPdf('blob');
}

function downloadBlob(blob, name) {
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob); a.download = name;
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 5000);
}

// Lưu file, cho chọn chỗ lưu (Chrome/Edge). Trình duyệt khác: tải về thư mục Tải về.
async function saveBlobAs(blob, fileName, ext, mime) {
  const name = safeName(fileName);
  if (window.showSaveFilePicker) {
    let h;
    try { h = await window.showSaveFilePicker({ suggestedName: name, startIn: 'downloads', types: [{ description: ext.toUpperCase(), accept: { [mime]: ['.' + ext] } }] }); }
    catch (e) { if (e.name === 'AbortError') return false; throw e; }
    const w = await h.createWritable(); await w.write(blob); await w.close();
    return true;
  }
  downloadBlob(blob, name);
  return true;
}

// Lưu một file PDF (chọn chỗ lưu trước, rồi mới tạo PDF)
async function savePdf(html, fileName) {
  const name = safeName(fileName);
  if (window.showSaveFilePicker) {
    let h;
    try { h = await window.showSaveFilePicker({ suggestedName: name, startIn: 'downloads', types: [{ description: 'PDF', accept: { 'application/pdf': ['.pdf'] } }] }); }
    catch (e) { if (e.name === 'AbortError') return; throw e; }
    showModal('Đang tạo PDF...', null);
    try { const blob = await htmlToPdfBlob(html); const w = await h.createWritable(); await w.write(blob); await w.close(); closeModal(); }
    catch (e) { closeModal(); throw e; }
    return;
  }
  showModal('Đang tạo PDF...', null);
  try { downloadBlob(await htmlToPdfBlob(html), name); closeModal(); }
  catch (e) { closeModal(); throw e; }
}

// Lưu nhiều PDF vào một thư mục tên bài kiểm tra.
// Chrome/Edge: chọn chỗ lưu, app tạo thư mục rồi ghi từng file. Trình duyệt khác: tải 1 file .zip chứa thư mục đó.
async function savePdfFolder(folderName, docs) {
  const folder = safeName(folderName);
  let dir = null;
  if (window.showDirectoryPicker) {
    try {
      const master = await getMasterFolder();
      dir = await master.getDirectoryHandle(folder, { create: true });
    } catch (e) {
      if (e.name !== 'AbortError') throw e; // bấm Huỷ (hoặc Chrome chặn thư mục đó): tải file .zip thay thế
    }
  }
  const msg = document.getElementById('modal-msg');
  showModal('Đang tạo PDF...', null);
  if (!dir) await loadScriptOnce(JSZIP_URL, 'JSZip');
  const zipRoot = dir ? null : new JSZip(), zip = dir ? null : zipRoot.folder(MASTER_FOLDER).folder(folder);
  for (let k = 0; k < docs.length; k++) {
    msg.textContent = `Đang tạo PDF ${k + 1}/${docs.length}: ${docs[k].name}`;
    const blob = await htmlToPdfBlob(docs[k].html);
    if (dir) {
      const w = await (await dir.getFileHandle(safeName(docs[k].name), { create: true })).createWritable();
      await w.write(blob); await w.close();
    } else zip.file(safeName(docs[k].name), blob);
  }
  if (!dir) {
    msg.textContent = 'Đang nén file...';
    downloadBlob(await zipRoot.generateAsync({ type: 'blob' }), folder + '.zip');
    return `Đã lưu ${docs.length} bài vào file ${folder}.zip trong thư mục Tải về (giải nén ra sẽ có “${MASTER_FOLDER}/${folder}”).`;
  }
  return `Đã lưu ${docs.length} bài vào thư mục “${MASTER_FOLDER}/${folder}”.`;
}

// ===== Thư mục tổng: mỗi lần lưu chọn chỗ, app tự tạo "KHTN6 - Bài đã chấm" trong đó =====
const MASTER_FOLDER = 'KHTN6 - Bài đã chấm';

async function getMasterFolder() {
  const parent = await window.showDirectoryPicker({ id: 'khtn6', mode: 'readwrite', startIn: 'downloads' });
  return parent.getDirectoryHandle(MASTER_FOLDER, { create: true });
}
