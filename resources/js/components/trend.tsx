import { useEffect, useRef, useState } from 'react';

const day = (d: string) => new Date(`${d}T00:00:00`).toLocaleDateString('id-ID', { day: 'numeric', month: 'short' });

export default function Trend({ data }: { data: { date: string; value: number }[] }) {
    const ref = useRef<HTMLDivElement>(null);
    const [width, setWidth] = useState(600);

    // Lebar ikut layar, tinggi dan ukuran huruf tetap
    useEffect(() => {
        const observer = new ResizeObserver(([entry]) => setWidth(entry.contentRect.width));
        if (ref.current) observer.observe(ref.current);
        return () => observer.disconnect();
    }, []);

    const values = data.map((d) => d.value);
    const low = Math.floor(Math.min(90, ...values) / 10) * 10;
    const high = Math.ceil(Math.max(100, ...values) / 10) * 10;
    const x = (i: number) => (data.length === 1 ? width / 2 : 55 + (i * (width - 85)) / (data.length - 1));
    const y = (v: number) => 12 + ((high - v) / (high - low || 1)) * 150;
    const every = Math.ceil(data.length / Math.max(2, Math.floor(width / 70)));

    return (
        <div ref={ref} className="w-full">
            {data.length === 0 ? (
                <p className="text-muted-foreground text-sm">Belum ada data di periode ini.</p>
            ) : (
                <svg width={width} height="195" className="block">
                    {[low, 90, 100].filter((v, i, all) => all.indexOf(v) === i).map((v) => (
                        <g key={v}>
                            <line x1="40" x2={width} y1={y(v)} y2={y(v)} className="stroke-border" strokeDasharray={v === 100 ? '5 5' : undefined} />
                            <text x="0" y={y(v) + 4} fontSize="12" className="fill-muted-foreground">{v}%</text>
                        </g>
                    ))}
                    <polyline fill="none" className="stroke-blue-600" strokeWidth="2" points={data.map((d, i) => `${x(i)},${y(d.value)}`).join(' ')} />
                    {data.map((d, i) => (
                        <g key={d.date}>
                            <circle cx={x(i)} cy={y(d.value)} r="4" className="fill-background stroke-blue-600" strokeWidth="2">
                                <title>{`${day(d.date)}: ${d.value}%`}</title>
                            </circle>
                            {i % every === 0 && <text x={x(i)} y="188" fontSize="12" textAnchor="middle" className="fill-muted-foreground">{day(d.date)}</text>}
                        </g>
                    ))}
                </svg>
            )}
        </div>
    );
}
