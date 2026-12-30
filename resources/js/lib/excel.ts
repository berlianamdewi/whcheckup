// Server tetap pakai CSV; di sini diubah dari/ke .xlsx
export async function downloadTemplate(url: string, name: string) {
    const XLSX = await import('xlsx');
    const response = await fetch(url);
    if (!response.ok) return window.alert('Template gagal diunduh.');
    const csv = (await response.text()).replace(/^\uFEFF/, '');
    const book = XLSX.read(csv, { type: 'string', FS: ';', raw: true });
    book.Sheets[book.SheetNames[0]]['!cols'] = [8, 12, 26, 18, 10, 10, 34, 30, 30, 30, 24].map((wch) => ({ wch }));
    XLSX.writeFile(book, name);
}

export async function excelToCsv(file: File) {
    const XLSX = await import('xlsx');
    const book = XLSX.read(await file.arrayBuffer(), { cellNF: true });
    const sheet = book.Sheets[book.SheetNames[0]];
    for (const key of Object.keys(sheet)) {
        const cell = sheet[key];
        if (key.startsWith('!') || cell.t !== 'n') continue;
        // Tanggal dan angka dikirim polos, tanpa format Excel
        const isDate = cell.z && XLSX.SSF.is_date(String(cell.z));
        cell.w = isDate ? XLSX.SSF.format('yyyy-mm-dd', cell.v) : String(cell.v);
    }
    return XLSX.utils.sheet_to_csv(sheet, { FS: ';' });
}
