//  Lädt ein WebAssembly-Modul der Engine und übersetzt zwischen JavaScript und Swift.
//  Das Modul bekommt nur Uhr, Zufall und Textausgabe. Dateien und Netz gibt es für Swift nicht.

const ENOSYS = 52, EBADF = 8;

function wasi(module, memory, log) {
  const view = () => new DataView(memory().buffer);
  const bytes = (p, n) => new Uint8Array(memory().buffer, p, n);
  const known = {
    args_sizes_get: (n, size) => { view().setUint32(n, 0, true); view().setUint32(size, 0, true); return 0; },
    args_get: () => 0,
    environ_sizes_get: (n, size) => { view().setUint32(n, 0, true); view().setUint32(size, 0, true); return 0; },
    environ_get: () => 0,
    clock_res_get: (_id, out) => { view().setBigUint64(out, 1000000n, true); return 0; },
    clock_time_get: (id, _precision, out) => {
      const ms = id === 0 ? Date.now() : performance.now();
      view().setBigUint64(out, BigInt(Math.round(ms * 1e6)), true);
      return 0;
    },
    random_get: (p, n) => { for (let i = 0; i < n; i += 65536) crypto.getRandomValues(bytes(p + i, Math.min(65536, n - i))); return 0; },
    sched_yield: () => 0,
    fd_write: (fd, vectors, count, written) => {
      let text = "", total = 0;
      for (let i = 0; i < count; i++) {
        const p = view().getUint32(vectors + i * 8, true), n = view().getUint32(vectors + i * 8 + 4, true);
        text += new TextDecoder().decode(bytes(p, n)); total += n;
      }
      view().setUint32(written, total, true);
      log(text.trimEnd());
      return 0;
    },
    fd_prestat_get: () => EBADF,
    fd_fdstat_get: () => EBADF,
    fd_close: () => EBADF,
    proc_exit: (code) => { throw new Error(`Modul beendet (${code})`); },
  };
  const imports = {};
  for (const { module: space, name } of WebAssembly.Module.imports(module)) {
    (imports[space] ??= {})[name] = (space === "wasi_snapshot_preview1" && known[name]) || (() => ENOSYS);
  }
  return imports;
}

export class Engine {
  static async load(response, log = console.log) {
    const source = await response;
    const module = source instanceof Response ? await WebAssembly.compileStreaming(source) : await WebAssembly.compile(source);
    const engine = new Engine();
    const instance = await WebAssembly.instantiate(module, wasi(module, () => engine.x.memory, log));
    engine.x = instance.exports;
    engine.x._initialize?.();
    return engine;
  }

  /// Kopiert Bytes in das Modul, ruft `use(zeiger, länge)` auf und gibt den Speicher wieder frei.
  with(data, use) {
    const input = typeof data === "string" ? new TextEncoder().encode(data) : data;
    const p = this.x.sf_alloc(input.length);
    new Uint8Array(this.x.memory.buffer, p, input.length).set(input);
    try { return use(p, input.length); } finally { this.x.sf_free(p); }
  }

  text(pointer) {
    if (!pointer) return null;
    const n = new DataView(this.x.memory.buffer).getUint32(pointer, true);
    const text = new TextDecoder().decode(new Uint8Array(this.x.memory.buffer, pointer + 4, n));
    this.x.sf_free(pointer);
    return text;
  }

  addPack(data) { return this.with(data, (p, n) => this.x.sf_add_pack(p, n)); }
  /// Gleicht ein Profil mit allen aufgenommenen Studien ab. Ergebnis: JSON-Text oder null, wenn das Profil nicht lesbar ist.
  matchText(profile, [year, month, day], details = true) {
    return this.text(this.with(profile, (p, n) => this.x.sf_match(p, n, year, month, day, details ? 1 : 0)));
  }
  addFile(name, data) { this.with(name, (a, b) => this.with(data, (p, n) => this.x.sf_suite_add(a, b, p, n))); }
  runSuite() { return JSON.parse(this.text(this.x.sf_suite_run())); }
  get memoryMB() { return Math.round(this.x.memory.buffer.byteLength / 1048576); }
}
