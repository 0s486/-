'use strict';
// 越狱检测面自检（研究阶段用 Frida 注入游戏后运行）
// 用途：查看游戏进程里实际可见的越狱/注入痕迹，不代表反作弊最终判定。
// 用法：frida -U -f <GAME_BUNDLE_ID> -l jb_probe.js  （或先启动游戏再 frida -U -n <进程名> -l jb_probe.js）

function sym(name) {
  if (typeof Module.getGlobalExportByName === 'function') return Module.getGlobalExportByName(name);
  return Module.getExportByName(null, name);
}

function checkPaths(paths) {
  const access = new NativeFunction(sym('access'), 'int', ['pointer', 'int']);
  const out = [];
  for (const p of paths) {
    try {
      const r = access(Memory.allocUtf8String(p), 0); // F_OK
      if (r === 0) out.push(p);
    } catch (e) { /* ignore */ }
  }
  return out;
}

const PATH_CANDIDATES = [
  '/var/jb', '/var/jb/.procursus_strapped', '/var/jb/usr/bin/sileo',
  '/var/jb/Applications/Sileo.app', '/var/jb/usr/lib/ellekit',
  '/var/jb/usr/lib/TweakInject.dylib', '/var/jb/usr/lib/libsubstitute.dylib',
  '/var/jb/usr/lib/libhooker.dylib', '/var/jb/usr/sbin/sshd',
  '/var/jb/usr/bin/frida-server', '/var/jb/usr/bin/bash', '/var/jb/bin/bash',
  '/usr/lib/libsubstrate.dylib', '/usr/lib/libsubstitute.dylib',
  '/usr/lib/TweakInject.dylib', '/Library/MobileSubstrate/DynamicLibraries',
  '/bin/bash', '/usr/sbin/sshd', '/usr/bin/ssh',
  '/Applications/TrollStore.app', '/var/mobile/Library/Preferences/com.opa334.trollstore.plist'
];

const SUSPICIOUS_RE = /(var\/jb|ellekit|substitute|substrate|tweakinject|frida|gum-js|gum-js-loop|linjector|libhooker|trollstore|trollfools|cycript|objection|sslkill|flex)/i;

console.log('===== DeltaProbe jb_probe =====');
console.log('arch=' + Process.arch + ' platform=' + Process.platform + ' pid=' + Process.pid);
try {
  const bundle = ObjC.classes.NSBundle.mainBundle().bundleIdentifier();
  const exec = ObjC.classes.NSBundle.mainBundle().executablePath();
  console.log('bundle=' + (bundle ? bundle.toString() : 'null'));
  console.log('executable=' + (exec ? exec.toString() : 'null'));
} catch (e) { console.log('bundle info unavailable: ' + e); }

try {
  const threads = Process.enumerateThreads();
  console.log('thread_count=' + threads.length);
  for (const t of threads) {
    if (t.name && SUSPICIOUS_RE.test(t.name)) console.log('SUSPICIOUS_THREAD ' + JSON.stringify(t.name) + ' id=' + t.id);
  }
} catch (e) { console.log('Thread enumeration error: ' + e); }

const mods = Process.enumerateModules();
let susp = 0;
console.log('module_count=' + mods.length);
for (const m of mods) {
  if (SUSPICIOUS_RE.test(m.name + ' ' + m.path)) {
    susp++;
    console.log('SUSPICIOUS_MODULE ' + m.name + ' path=' + m.path + ' base=' + m.base + ' size=' + m.size);
  }
}
console.log('suspicious_module_count=' + susp);

const hitPaths = checkPaths(PATH_CANDIDATES);
console.log('visible_jb_paths=' + JSON.stringify(hitPaths));

try {
  const env = ObjC.classes.NSProcessInfo.processInfo().environment();
  const keys = env.allKeys();
  const n = Number(keys.count());
  for (let i = 0; i < n; i++) {
    const k = keys.objectAtIndex(i).toString();
    if (/DYLD|FRIDA|JB|TROLL|SUBSTRATE|THEOS/i.test(k)) {
      console.log('ENV ' + k + '=' + env.objectForKey_(keys.objectAtIndex(i)).toString());
    }
  }
} catch (e) { console.log('env enumeration failed: ' + e); }

console.log('===== done =====');
