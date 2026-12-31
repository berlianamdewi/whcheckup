export type RekapRow = { date: string; unit: string; actual: number; target: number };
const months = ['jan', 'feb', 'mar', 'apr', 'mei', 'jun', 'jul', 'agu', 'sep', 'okt', 'nov', 'des'];

export async function readRekap(file: File): Promise<RekapRow[]> {
    const XLSX = await import('xlsx');
    const book = XLSX.read(await file.arrayBuffer());
    const grid = XLSX.utils.sheet_to_json<unknown[]>(book.Sheets[book.SheetNames[0]], { header: 1, raw: true });
    const head = grid.findIndex((r) => /^(date|tanggal)$/i.test(String(r[0] ?? '').trim()));
    if (head < 1) return [];

    // Nama tim ada satu baris di atas judul DATE
    const teams = Array.from(grid[head - 1], (v, col) => ({ name: String(v ?? '').trim(), col })).filter((t) => /^(team|tim|line)\s*\S+$/i.test(t.name));
    const date = (v: unknown) => {
        if (typeof v === 'number') return XLSX.SSF.format('yyyy-mm-dd', v);
        const m = String(v ?? '').trim().match(/^(\d{1,2})[\s-]+([a-z]{3})[a-z]*[\s-]+(\d{4})$/i);
        const month = m ? months.indexOf(m[2].toLowerCase()) + 1 : 0;
        return m && month ? `${m[3]}-${String(month).padStart(2, '0')}-${m[1].padStart(2, '0')}` : null;
    };
    const num = (v: unknown) => (typeof v === 'number' ? Math.round(v) : /^\d[\d.,]*$/.test(String(v ?? '')) ? Number(String(v).replace(/[.,]/g, '')) : null);

    return grid.slice(head + 1).flatMap((r) => {
        const d = date(r[0]);
        if (!d) return [];
        return teams.flatMap((t) => {
            const actual = num(r[t.col]);
            const target = num(r[t.col + 1]);
            return actual === null || target === null ? [] : [{ date: d, unit: t.name, actual, target }];
        });
    });
}

export async function blankRekap() {
    const XLSX = await import('xlsx');
    const sheet = XLSX.utils.aoa_to_sheet([
        ['', 'TEAM 1', '', 'TEAM 2', '', 'TEAM 3', ''],
        ['DATE', 'QTY', 'TARGET', 'QTY', 'TARGET', 'QTY', 'TARGET'],
        ['01 Des 2026'],
    ]);
    sheet['!cols'] = Array(7).fill({ wch: 14 });
    const book = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(book, sheet, 'Rekap');
    XLSX.writeFile(book, 'template-rekap.xlsx');
}
