// The app's settings file for a returning user: an account, history, favourites.  node seed.mjs [light]
import * as fx from './fixtures.mjs';
const base = 'http://10.0.2.2:8090'; const abs = (s) => (s && s.startsWith('/') ? base + s : s);
const live = (s) => ({ type: 'live', id: String(s.stream_id), name: s.name, icon: abs(s.stream_icon), num: String(s.num), cat: s.category_id });
const movie = (s) => ({ type: 'movie', id: String(s.stream_id), name: s.name, icon: abs(s.stream_icon), ext: 'mp4', cat: s.category_id, added: Number(s.added) });
const series = (s) => ({ type: 'series', id: String(s.series_id), name: s.name, icon: abs(s.cover), cat: s.category_id });
const show = fx.series[2]; const ep = { type: 'episode', id: String(show.series_id * 100 + 13), name: 'Low Tide', ext: 'mp4', num: '4', season: 1, pid: String(show.series_id), pname: show.name, picon: abs(show.cover) };
const cont = [fx.movies[3], fx.movies[40], fx.movies[77], fx.movies[120]].map(movie);
cont[0].name = 'TOP - Doctor Strange in the Multiverse of Madness (2022)'; cont[1].name = '4K-OSN+ - Dune (2021)';
const str = { accounts: [{ id: '', name: 'Demo', server: base, user: 'demo', pass: 'demo', ua: '', ok: true }], hist_live: fx.live.slice(0, 12).map(live), hist_vod: [ep, ...cont],
  fav_live: [14, 30, 2, 51, 66, 90].map((i) => live(fx.live[i])), fav_movie: fx.movies.slice(10, 20).map(movie).map((m, i) => ({ ...m, tmdb: ['949', '155', '27205', '157336', '603', '13', '680', '550', '120', '122'][i] })), fav_series: fx.series.slice(5, 13).map(series) };
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;');
const last = { type: 'episode', id: '800411', name: 'Nearly over', ext: 'mp4', num: '2', season: 1, pid: '8004', pname: fx.find('series', 8004).name };
str.hist_vod.push(last);
// New episodes: 8003 watched up to the one before the last (so it goes into Continue Watching), 8005 a favourite with one more than last time, 8006 (fixtures) came out two days ago
const eps = (id) => Object.entries(fx.seriesInfo(id).episodes).filter(([s]) => s !== '0').flatMap(([, l]) => l); const rank = (e) => e.season * 100000 + e.episode_num;
const e3 = eps(8003); const prev = e3.at(-2); const s3 = fx.find('series', 8003);
str.hist_vod.push({ type: 'episode', id: prev.id, name: prev.title, ext: 'mp4', num: String(prev.episode_num), season: prev.season, pid: '8003', pname: s3.name, picon: abs(s3.cover) });
str.neweps = Object.fromEntries([8003, 8005].map((id) => [id, { b: rank(eps(id).at(-2)), t: rank(eps(id).at(-2)), f: 0, m: 1, c: 1, n: [] }]));
const watched = `<set name="watched"><string>episode:${prev.id}</string></set>`;
const long = { 'dur_episode:800411': 660000, 'pos_episode:800411': 619000 }; [ep, ...cont].forEach((i, n) => { long[`dur_${i.type}:${i.id}`] = 660000; long[`pos_${i.type}:${i.id}`] = 200000 + n * 70000; });
console.log(`<?xml version='1.0' encoding='utf-8' standalone='yes' ?>\n<map>\n<string name="current"></string>\n${Object.entries(str).map(([k, v]) => `<string name="${k}">${esc(JSON.stringify(v))}</string>`).join('\n')}\n`
  + `${Object.entries(long).map(([k, v]) => `<long name="${k}" value="${v}" />`).join('\n')}\n${watched}\n<boolean name="cloud_sync" value="false" />\n<boolean name="vlc_fix_v2" value="true" />\n<boolean name="dark" value="${process.argv[2] !== 'light'}" />\n</map>`);
