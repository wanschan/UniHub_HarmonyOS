/** JSON 安全取值工具：ArkTS 严格模式下替代 Kotlin 的 Map<*, *> / Any? 访问 */

export function parseJson(text: string): Object | null {
  try {
    return JSON.parse(text) as Object;
  } catch (err) {
    return null;
  }
}

export function jObj(v: Object | null | undefined): Record<string, Object> | null {
  if (v === null || v === undefined) {
    return null;
  }
  if (typeof v === 'object' && !Array.isArray(v)) {
    return v as Record<string, Object>;
  }
  return null;
}

export function jArr(v: Object | null | undefined): Object[] | null {
  if (v === null || v === undefined) {
    return null;
  }
  if (Array.isArray(v)) {
    return v as Object[];
  }
  return null;
}

export function jStr(v: Object | null | undefined): string {
  if (v === null || v === undefined) {
    return '';
  }
  if (typeof v === 'string') {
    return (v as string).trim();
  }
  if (typeof v === 'number' || typeof v === 'boolean') {
    return v.toString().trim();
  }
  return '';
}

export function jNum(v: Object | null | undefined, def: number = 0): number {
  if (v === null || v === undefined) {
    return def;
  }
  if (typeof v === 'number') {
    return v as number;
  }
  if (typeof v === 'string') {
    const s = (v as string).trim();
    if (s.length === 0) {
      return def;
    }
    const n = Number.parseFloat(s);
    return Number.isNaN(n) ? def : n;
  }
  return def;
}

export function jInt(v: Object | null | undefined, def: number = 0): number {
  const n = jNum(v, def);
  return Math.floor(n);
}

export function jBool(v: Object | null | undefined, def: boolean = false): boolean {
  if (v === null || v === undefined) {
    return def;
  }
  if (typeof v === 'boolean') {
    return v as boolean;
  }
  if (typeof v === 'string') {
    const s = (v as string).trim().toLowerCase();
    return s === 'true' || s === '1';
  }
  if (typeof v === 'number') {
    return (v as number) !== 0;
  }
  return def;
}

export function jStrList(v: Object | null | undefined): string[] {
  const arr = jArr(v);
  if (arr === null) {
    return [];
  }
  const out: string[] = [];
  for (let i = 0; i < arr.length; i++) {
    const s = jStr(arr[i]);
    if (s.length > 0) {
      out.push(s);
    }
  }
  return out;
}
