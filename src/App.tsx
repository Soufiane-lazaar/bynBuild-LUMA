import { useEffect, useRef, useState } from "react";
import workflow from "../flutter_app/build.yml?raw";

type Track = { name: string; url: string };

const fmt = (s: number) =>
  !isFinite(s) ? "0:00" : `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, "0")}`;

export default function App() {
  const [tracks, setTracks] = useState<Track[]>([]);
  const [cur, setCur] = useState(-1);
  const [playing, setPlaying] = useState(false);
  const [pos, setPos] = useState(0);
  const [dur, setDur] = useState(0);
  const [vol, setVol] = useState(1);
  const [err, setErr] = useState("");
  const [copied, setCopied] = useState(false);
  const audio = useRef<HTMLAudioElement>(null);

  useEffect(() => {
    if (audio.current) audio.current.volume = vol;
  }, [vol]);

  const open = (i: number) => {
    setCur(i);
    setErr("");
    setTimeout(() => audio.current?.play().catch(() => setErr("تعذّر تشغيل هذا الملف")), 0);
  };
  const add = (files: FileList | null) => {
    if (!files) return;
    const t = Array.from(files)
      .filter((f) => f.type.startsWith("audio/"))
      .map((f) => ({ name: f.name.replace(/\.[^.]+$/, ""), url: URL.createObjectURL(f) }));
    if (!t.length) return setErr("اختر ملفات صوتية فقط");
    setTracks((p) => [...p, ...t]);
    if (cur < 0) {
      setTimeout(() => open(tracks.length), 0);
    }
  };
  const toggle = () => {
    if (cur < 0) return;
    const a = audio.current!;
    a.paused ? a.play() : a.pause();
  };
  const next = () => tracks.length && open((cur + 1) % tracks.length);
  const prev = () => tracks.length && open(cur <= 0 ? tracks.length - 1 : cur - 1);
  const t = tracks[cur];
  const hue = t ? [...t.name].reduce((a, c) => (a * 31 + c.charCodeAt(0)) % 360, 7) : 340;

  return (
    <div dir="rtl" className="min-h-screen bg-[#111114] text-white font-sans">
      <div
        className="min-h-screen transition-colors duration-700"
        style={{ background: `linear-gradient(180deg, hsl(${hue} 45% 18%), #111114 70%)` }}
      >
        <div className="max-w-5xl mx-auto px-5 py-10 grid md:grid-cols-2 gap-10 items-center">
          <div>
            <span className="inline-block text-xs px-3 py-1 rounded-full bg-white/10 border border-white/15 mb-4">
              تطبيق أندرويد • Flutter
            </span>
            <h1 className="text-4xl md:text-5xl font-bold leading-tight mb-4">مشغّل الموسيقى</h1>
            <p className="text-white/70 mb-6 leading-8">
              مشغّل موسيقى محلي بتصميم زجاجي داكن يدعم العربية (RTL). يشغّل ملفات الصوت من جهازك، مع
              المفضلة والعشوائي والتكرار والتحكم بالصوت وحفظ المكتبة.
            </p>
            <a
              href="./music_player_flutter.zip"
              download
              className="inline-flex items-center gap-2 px-6 py-3 rounded-full font-semibold bg-gradient-to-br from-[#ff4d6d] to-[#e5254b] shadow-[0_0_30px_rgba(229,37,75,.45)] hover:scale-105 transition"
            >
              ⬇ تحميل مشروع Flutter (ZIP)
            </a>
            <ol className="mt-6 text-sm text-white/60 space-y-1 list-decimal pr-5">
              <li>فك الضغط وارفع الملفات إلى مستودع GitHub (في الجذر).</li>
              <li>افتح Actions ← Build APK ← انتظر انتهاء البناء.</li>
              <li>حمّل music-player-apk من Artifacts وثبّته.</li>
            </ol>
            <div className="mt-6 rounded-2xl bg-white/[0.06] border border-white/10 p-4">
              <p className="text-sm font-semibold mb-1">ظهرت رسالة «لا يوجد ملف بناء»؟</p>
              <p className="text-xs text-white/60 leading-6 mb-3">
                المجلد المخفي <span dir="ltr">.github</span> لا يُرفع أحيانًا من الجوال. في GitHub اختر
                Add file ← Create new file، واكتب الاسم{" "}
                <span dir="ltr" className="text-white">.github/workflows/build.yml</span>، ثم الصق المحتوى
                أدناه واضغط Commit.
              </p>
              <button
                onClick={() => {
                  navigator.clipboard
                    .writeText(workflow)
                    .then(() => setCopied(true))
                    .catch(() => setErr("تعذّر النسخ، انسخ النص يدويًا"));
                  setTimeout(() => setCopied(false), 2000);
                }}
                className="px-4 py-2 rounded-full bg-white/10 hover:bg-white/15 border border-white/10 text-sm"
              >
                {copied ? "✓ تم النسخ" : "نسخ محتوى build.yml"}
              </button>
              <pre
                dir="ltr"
                className="mt-3 max-h-40 overflow-auto text-[11px] text-white/70 bg-black/30 rounded-xl p-3"
              >
                {workflow}
              </pre>
            </div>
          </div>

          <div className="rounded-[32px] p-5 bg-white/[0.07] border border-white/10 backdrop-blur-xl shadow-2xl max-w-sm w-full mx-auto">
            <p className="text-center text-xs text-white/50 mb-3">معاينة تجريبية على الويب</p>
            <div
              className={`aspect-square rounded-3xl flex items-center justify-center text-7xl transition-transform duration-300 ${
                playing ? "scale-100" : "scale-90"
              }`}
              style={{
                background: `linear-gradient(135deg, hsl(${hue} 65% 55%), hsl(${hue} 60% 14%))`,
                boxShadow: `0 20px 50px hsl(${hue} 65% 45% / .4)`,
              }}
            >
              ♪
            </div>
            <div className="mt-4 text-lg font-bold truncate">{t ? t.name : "لا توجد أغنية"}</div>
            <div className="text-sm text-white/50">
              {t ? `${cur + 1} من ${tracks.length}` : "أضف ملفات صوتية من جهازك"}
            </div>

            <input
              type="range"
              dir="ltr"
              min={0}
              max={dur || 1}
              step={0.1}
              value={pos}
              disabled={!t}
              onChange={(e) => {
                if (audio.current) audio.current.currentTime = +e.target.value;
              }}
              className="w-full mt-3 accent-[#e5254b]"
            />
            <div dir="ltr" className="flex justify-between text-xs text-white/50">
              <span>{fmt(pos)}</span>
              <span>{fmt(dur)}</span>
            </div>

            <div dir="ltr" className="flex items-center justify-center gap-6 my-3">
              <button onClick={prev} className="text-2xl" aria-label="السابق">⏮</button>
              <button
                onClick={t ? toggle : undefined}
                aria-label="تشغيل"
                className="w-16 h-16 rounded-full text-2xl bg-gradient-to-br from-[#ff4d6d] to-[#e5254b] shadow-[0_0_22px_rgba(229,37,75,.5)]"
              >
                {playing ? "⏸" : "▶"}
              </button>
              <button onClick={next} className="text-2xl" aria-label="التالي">⏭</button>
            </div>
            <div dir="ltr" className="flex items-center gap-2 text-white/60">
              🔈
              <input
                type="range"
                min={0}
                max={1}
                step={0.01}
                value={vol}
                onChange={(e) => setVol(+e.target.value)}
                className="flex-1 accent-white"
              />
              🔊
            </div>

            <label className="block mt-4 text-center py-2.5 rounded-full bg-white/10 hover:bg-white/15 cursor-pointer text-sm border border-white/10">
              + إضافة أغانٍ
              <input type="file" accept="audio/*" multiple hidden onChange={(e) => add(e.target.files)} />
            </label>
            {err && <p className="text-center text-sm text-red-400 mt-2">{err}</p>}

            {tracks.length > 0 && (
              <ul className="mt-3 max-h-40 overflow-auto space-y-1">
                {tracks.map((x, i) => (
                  <li key={x.url}>
                    <button
                      onClick={() => open(i)}
                      className={`w-full text-right px-3 py-2 rounded-xl text-sm truncate ${
                        i === cur ? "bg-[#e5254b]/25 border border-[#e5254b]/50" : "bg-white/5"
                      }`}
                    >
                      {x.name}
                    </button>
                  </li>
                ))}
              </ul>
            )}
            <audio
              ref={audio}
              src={t?.url}
              onPlay={() => setPlaying(true)}
              onPause={() => setPlaying(false)}
              onTimeUpdate={(e) => setPos(e.currentTarget.currentTime)}
              onLoadedMetadata={(e) => setDur(e.currentTarget.duration)}
              onEnded={next}
              onError={() => t && setErr("تعذّر تشغيل هذا الملف")}
            />
          </div>
        </div>
      </div>
    </div>
  );
}
