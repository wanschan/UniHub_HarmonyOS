import { fileIo as fs } from '@kit.CoreFileKit';
import { http } from '@kit.NetworkKit';
import { AppCtx } from '../common/AppCtx';
import { Prefs } from '../common/Prefs';
import { LibraryRemote, LibraryRow } from './LibraryRemote';

/** 学科门类（教育部 12 个门类） */
export const LIBRARY_CATEGORIES: string[] = [
  '哲学', '经济学', '法学', '教育学', '文学', '历史学',
  '理学', '工学', '农学', '医学', '管理学', '艺术学'
];

/** 一份资料 */
export class LibraryItem {
  id: string;
  category: string;
  title: string;
  desc: string;
  fileName: string;
  filePath: string;
  size: number;
  uploader: string;
  ownerId: string;
  createdAt: number;
  sample: boolean;
  /** 服务端公开文件 URL；为空表示仅本机存在（旧版本机上传） */
  fileUrl: string;

  constructor(id: string, category: string, title: string, desc: string, fileName: string,
    filePath: string, size: number, uploader: string, ownerId: string, createdAt: number,
    sample: boolean = false, fileUrl: string = '') {
    this.id = id;
    this.category = category;
    this.title = title;
    this.desc = desc;
    this.fileName = fileName;
    this.filePath = filePath;
    this.size = size;
    this.uploader = uploader;
    this.ownerId = ownerId;
    this.createdAt = createdAt;
    this.sample = sample;
    this.fileUrl = fileUrl;
  }
}

/** 拆出动态里的关联资料信息：body 为纯正文，itemId/itemTitle 为挂的资料（无则空串） */
export class LinkedContent {
  body: string;
  itemId: string;
  itemTitle: string;

  constructor(body: string, itemId: string, itemTitle: string) {
    this.body = body;
    this.itemId = itemId;
    this.itemTitle = itemTitle;
  }
}

interface LibJson {
  id: string;
  category: string;
  title: string;
  desc: string;
  fileName: string;
  filePath: string;
  size: number;
  uploader: string;
  ownerId: string;
  createdAt: number;
  fileUrl: string;
}

const MB: number = 1024 * 1024;
const DAY: number = 24 * 60 * 60 * 1000;
const SEED_NOW: number = Date.now();

function seed(id: string, category: string, title: string, desc: string, fileName: string,
  sizeMb: number, uploader: string, daysAgo: number): LibraryItem {
  return new LibraryItem(id, category, title, desc, fileName, '', Math.round(sizeMb * MB),
    uploader, 'seed', SEED_NOW - daysAgo * DAY, true);
}

/** 内置示例资料：每个学科门类两份，展示分类与卡片样式 */
const SAMPLES: LibraryItem[] = [
  seed('s01', '哲学', '哲学导论 课堂笔记整理', '整理自课堂板书与课件，覆盖形而上学、认识论与伦理学的基本问题。',
    '哲学导论_课堂笔记.pdf', 2.1, '林知远', 1),
  seed('s02', '哲学', '马克思主义基本原理 期末复习手册', '核心概念、原理与常考辨析题整理，附答题框架。',
    '马原_期末复习手册.pdf', 1.6, '苏晚', 3),

  seed('s03', '经济学', '微观经济学 图形与公式速查', '供需曲线、弹性、消费者选择与市场结构一页速查。',
    '微观经济学_速查.pdf', 1.8, '陈一鸣', 2),
  seed('s04', '经济学', '计量经济学 Stata 上机实验指南', '含数据清洗、回归命令与结果解读，适合实验课参考。',
    '计量经济学_Stata实验.zip', 6.4, '何嘉禾', 5),

  seed('s05', '法学', '宪法学 核心法条与案例汇编', '基本权利、国家机构相关法条与典型宪法案例梳理。',
    '宪法学_法条与案例.pdf', 3.2, '周明哲', 2),
  seed('s06', '法学', '民法总论 期末背诵清单', '民事主体、民事法律行为、代理与诉讼时效重点。',
    '民法总论_背诵清单.docx', 0.9, '许清和', 6),

  seed('s07', '教育学', '教育学原理 重点梳理', '教育目的、课程、教学与师生关系核心知识框架。',
    '教育学原理_重点.pdf', 1.3, '丁若溪', 4),
  seed('s08', '教育学', '教育心理学 考点速记', '学习理论、动机、迁移与个体差异高频考点汇总。',
    '教育心理学_考点速记.pdf', 1.5, '丁若溪', 7),

  seed('s09', '文学', '中国古代文学史 作品选读笔记', '先秦至明清代表作家作品脉络与名句赏析。',
    '古代文学史_作品选读.pdf', 2.6, '顾言', 1),
  seed('s10', '文学', '现当代文学 名词解释汇总', '文学社团、思潮与代表作家作品的名词解释模板。',
    '现当代文学_名词解释.docx', 0.7, '顾言', 8),

  seed('s11', '历史学', '中国近代史 时间轴整理', '从鸦片战争到新中国成立的重要事件时间轴。',
    '中国近代史_时间轴.pdf', 1.5, '沈砚', 3),
  seed('s12', '历史学', '世界史 大事年表（中英对照）', '按世纪排列的世界史大事年表，含英文术语对照。',
    '世界史_大事年表.pdf', 2.4, '沈砚', 9),

  seed('s13', '理学', '高等数学 期末复习提纲（上）', '极限、导数、积分与应用题型全归纳。',
    '高等数学上_复习提纲.pdf', 3.0, '陆星野', 1),
  seed('s14', '理学', '线性代数 公式手册', '行列式、矩阵、特征值与二次型公式速查。',
    '线性代数_公式手册.pdf', 1.2, '陆星野', 4),

  seed('s15', '工学', '计算机组成原理 期末复习提纲', '数据表示、指令系统、存储层次与流水线重点。',
    '计组_期末复习提纲.pdf', 3.2, '江屿', 2),
  seed('s16', '工学', '数据结构与算法 面试高频题解', '链表、树、图与动态规划高频题思路与代码。',
    '数据结构_面试高频题解.zip', 4.8, '江屿', 5),

  seed('s17', '农学', '植物生理学 实验报告模板', '光合作用、蒸腾作用与矿质营养实验报告模板。',
    '植物生理学_实验模板.docx', 0.5, '宋禾', 6),
  seed('s18', '农学', '遗传学 知识点框架', '孟德尔定律、连锁互换与基因突变知识框架图。',
    '遗传学_知识框架.pdf', 1.4, '宋禾', 10),

  seed('s19', '医学', '系统解剖学 速记图谱', '骨学、关节学与内脏学重点结构标注版图谱。',
    '系统解剖学_速记图谱.pdf', 8.6, '白芷', 2),
  seed('s20', '医学', '生理学 名词解释全集', '细胞生理、血液、循环与神经生理名词解释。',
    '生理学_名词解释.pdf', 1.1, '白芷', 7),

  seed('s21', '管理学', '管理学原理 案例分析汇编', '计划、组织、领导与控制职能的经典案例与答题要点。',
    '管理学原理_案例分析.pdf', 2.2, '程远', 3),
  seed('s22', '管理学', '会计学基础 分录练习题', '常见经济业务会计分录练习及参考答案。',
    '会计学基础_分录练习.docx', 0.9, '程远', 8),

  seed('s23', '艺术学', '中国美术史 名作精讲', '按朝代梳理代表画家、作品与艺术流派。',
    '中国美术史_名作精讲.pdf', 5.1, '叶青', 4),
  seed('s24', '艺术学', '设计基础 色彩构成参考', '色彩三要素、对比与调和配色案例合集。',
    '设计基础_色彩构成.zip', 3.7, '叶青', 11)
];

/**
 * 资料库数据层：内置示例 + 本机上传（文件复制到 filesDir/library，元数据存 Prefs）。
 * 上传文件只存在本机沙箱；删除仅允许删除本人上传。
 */
export class LibraryStore {
  static readonly CATEGORIES: string[] = LIBRARY_CATEGORIES;
  private static readonly K_ITEMS: string = 'library:items';

  /** 读取全部资料：本机上传 + 示例，按上传时间倒序 */
  static list(): LibraryItem[] {
    const out: LibraryItem[] = [];
    const saved = LibraryStore.saved();
    for (let i = 0; i < saved.length; i++) {
      out.push(saved[i]);
    }
    for (let i = 0; i < SAMPLES.length; i++) {
      out.push(SAMPLES[i]);
    }
    out.sort((a: LibraryItem, b: LibraryItem) => b.createdAt - a.createdAt);
    return out;
  }

  /** 本机上传的资料（Prefs） */
  static saved(): LibraryItem[] {
    const raw = Prefs.str(LibraryStore.K_ITEMS, '');
    if (raw.length === 0) {
      return [];
    }
    try {
      const arr = JSON.parse(raw) as LibJson[];
      const out: LibraryItem[] = [];
      for (let i = 0; i < arr.length; i++) {
        const o = arr[i];
        const title = typeof o.title === 'string' ? o.title : '';
        if (title.length === 0) {
          continue;
        }
        out.push(new LibraryItem(
          typeof o.id === 'string' ? o.id : 'lib' + i,
          typeof o.category === 'string' ? o.category : LibraryStore.CATEGORIES[0],
          title,
          typeof o.desc === 'string' ? o.desc : '',
          typeof o.fileName === 'string' ? o.fileName : '',
          typeof o.filePath === 'string' ? o.filePath : '',
          typeof o.size === 'number' ? o.size : 0,
          typeof o.uploader === 'string' ? o.uploader : '同学',
          typeof o.ownerId === 'string' ? o.ownerId : '',
          typeof o.createdAt === 'number' ? o.createdAt : 0,
          false,
          typeof o.fileUrl === 'string' ? o.fileUrl : ''
        ));
      }
      return out;
    } catch (err) {
      return [];
    }
  }

  private static saveSaved(items: LibraryItem[]): void {
    const arr: LibJson[] = [];
    for (let i = 0; i < items.length; i++) {
      const it = items[i];
      arr.push({
        id: it.id,
        category: it.category,
        title: it.title,
        desc: it.desc,
        fileName: it.fileName,
        filePath: it.filePath,
        size: it.size,
        uploader: it.uploader,
        ownerId: it.ownerId,
        createdAt: it.createdAt,
        fileUrl: it.fileUrl
      });
    }
    Prefs.putStr(LibraryStore.K_ITEMS, JSON.stringify(arr));
  }

  /**
   * 上传资料（对应 Android LibraryStore.addUpload）：
   * 文件复制到本机沙箱 filesDir/library → 上传 Supabase Storage → 写入 library_items 表。
   * 上传失败抛 Error（由页面 toast），并清掉本次本地副本，不留「只在本机」的假上传。
   */
  static async addUpload(category: string, title: string, desc: string, sourceUri: string,
    fileName: string, uploader: string, ownerId: string): Promise<LibraryItem> {
    if (ownerId.trim().length === 0) {
      throw new Error('请先登录后再上传资料');
    }
    const root = AppCtx.filesDir();
    if (root.length === 0) {
      throw new Error('本机存储不可用');
    }
    const dir = root + '/library';
    try {
      fs.mkdirSync(dir, true);
    } catch (err) {
    }

    const id = 'lib' + Date.now() + '-' + Math.floor(Math.random() * 1000000);
    let ext = '';
    const dot = fileName.lastIndexOf('.');
    if (dot >= 0 && dot < fileName.length - 1) {
      ext = fileName.substring(dot + 1).replace(new RegExp('[^A-Za-z0-9]', 'g'), '');
      if (ext.length > 8) {
        ext = ext.substring(0, 8);
      }
    }
    const dest = dir + '/' + id + (ext.length > 0 ? '.' + ext : '');

    // 来源文件是 DocumentPicker 返回的 file://docs/... URI：
    // 直接把 URI 交给 openSync 打开，再按块读到目标文件（不用 accessSync / copyFileSync，
    // 这两个接口对 docs URI 的路径解析会报 ENOENT）。
    const size = LibraryStore.copyUriTo(sourceUri, dest);
    if (size <= 0) {
      try {
        fs.unlinkSync(dest);
      } catch (err) {
      }
      throw new Error('文件内容为空');
    }

    const safeName = fileName.trim().length > 0 ? fileName.trim() : '未命名文件';
    const cleanTitle = title.trim();
    const cleanDesc = desc.trim();
    let row: LibraryRow;
    try {
      row = await LibraryRemote.upload(id, category, cleanTitle, cleanDesc, dest, safeName,
        LibraryStore.mimeOf(safeName), uploader, ownerId);
    } catch (e) {
      try {
        fs.unlinkSync(dest);
      } catch (err) {
      }
      const er = e as Error;
      throw new Error('上传到服务端失败：' + (er.message.length > 0 ? er.message : '网络错误'));
    }

    const item = new LibraryItem(id, category, cleanTitle, cleanDesc, safeName, dest, size,
      uploader, ownerId, row.createdAt > 0 ? row.createdAt : Date.now(), false, row.fileUrl);
    const saved = LibraryStore.saved();
    saved.unshift(item);
    LibraryStore.saveSaved(saved);
    return item;
  }

  /**
   * 从服务端刷新资料列表并写回本地缓存。
   * 旧版本机上传（fileUrl 为空）不丢：服务端没有的继续留在缓存里。
   */
  static async refresh(): Promise<LibraryItem[]> {
    const rows = await LibraryRemote.list();
    const existing = LibraryStore.saved();
    const merged: LibraryItem[] = [];
    const remoteIds: string[] = [];
    for (let i = 0; i < rows.length; i++) {
      const row = rows[i];
      let localPath = '';
      for (let j = 0; j < existing.length; j++) {
        if (existing[j].id === row.id && existing[j].filePath.length > 0) {
          try {
            if (fs.statSync(existing[j].filePath).size > 0) {
              localPath = existing[j].filePath;
            }
          } catch (err) {
          }
          break;
        }
      }
      merged.push(new LibraryItem(
        row.id,
        row.category.length > 0 ? row.category : LibraryStore.CATEGORIES[0],
        row.title,
        row.description,
        row.fileName,
        localPath,
        row.size,
        row.uploader.length > 0 ? row.uploader : '同学',
        row.ownerId,
        row.createdAt,
        false,
        row.fileUrl
      ));
      remoteIds.push(row.id);
    }
    const legacy: LibraryItem[] = [];
    for (let i = 0; i < existing.length; i++) {
      if (existing[i].fileUrl.length === 0 && remoteIds.indexOf(existing[i].id) < 0) {
        legacy.push(existing[i]);
      }
    }
    LibraryStore.saveSaved(merged.concat(legacy));
    return LibraryStore.list();
  }

  /** 这份资料在本机的文件位置；别的设备上传的资料在下载前不存在 */
  static localFile(item: LibraryItem): string {
    if (item.filePath.length > 0) {
      return item.filePath;
    }
    const root = AppCtx.filesDir();
    const dir = root + '/library';
    let ext = '';
    const dot = item.fileName.lastIndexOf('.');
    if (dot >= 0 && dot < item.fileName.length - 1) {
      ext = item.fileName.substring(dot + 1).replace(new RegExp('[^A-Za-z0-9]', 'g'), '');
      if (ext.length > 8) {
        ext = ext.substring(0, 8);
      }
    }
    return dir + '/' + item.id + (ext.length > 0 ? '.' + ext : '');
  }

  /** 本机是否已有可读文件 */
  static hasLocal(item: LibraryItem): boolean {
    const path = LibraryStore.localFile(item);
    try {
      return fs.statSync(path).size > 0;
    } catch (err) {
      return false;
    }
  }

  /**
   * 把服务端资料下载到本机沙箱（对应 Android LibraryStore.download）。
   * 已有本地文件直接返回；下载先写 .part 再改名，避免半截文件被当成已缓存。
   */
  static async download(item: LibraryItem): Promise<string> {
    const dest = LibraryStore.localFile(item);
    try {
      if (fs.statSync(dest).size > 0) {
        return dest;
      }
    } catch (err) {
    }
    if (item.fileUrl.length === 0) {
      throw new Error('这份资料没有可下载的文件');
    }
    const root = AppCtx.filesDir();
    if (root.length === 0) {
      throw new Error('本机存储不可用');
    }
    try {
      fs.mkdirSync(root + '/library', true);
    } catch (err) {
    }
    const tmp = dest + '.part';
    try {
      fs.unlinkSync(tmp);
    } catch (err) {
    }
    const req = http.createHttp();
    try {
      const opts: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 15000,
        readTimeout: 300000
      };
      const res = await req.request(item.fileUrl, opts);
      if (res.responseCode < 200 || res.responseCode >= 300) {
        throw new Error('下载失败（HTTP ' + res.responseCode + '）');
      }
      const data = res.result as ArrayBuffer;
      if (data === undefined || data === null || data.byteLength <= 0) {
        throw new Error('下载的文件为空');
      }
      const f = fs.openSync(tmp, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(f.fd, data);
      } finally {
        fs.closeSync(f);
      }
    } catch (e) {
      try {
        fs.unlinkSync(tmp);
      } catch (err) {
      }
      throw e as Error;
    } finally {
      req.destroy();
    }
    try {
      fs.renameSync(tmp, dest);
    } catch (e) {
      try {
        fs.unlinkSync(tmp);
      } catch (err) {
      }
      throw new Error('无法保存下载的文件');
    }
    // 回写本机路径，之后直接命中缓存
    const saved = LibraryStore.saved();
    for (let i = 0; i < saved.length; i++) {
      if (saved[i].id === item.id) {
        saved[i].filePath = dest;
        LibraryStore.saveSaved(saved);
        break;
      }
    }
    return dest;
  }

  /** 删除本人上传的资料（对应 Android LibraryStore.remove）：先删服务端，再删本机缓存与文件 */
  static async remove(id: string, ownerId: string): Promise<boolean> {
    const saved = LibraryStore.saved();
    let idx = -1;
    for (let i = 0; i < saved.length; i++) {
      if (saved[i].id === id) {
        idx = i;
        break;
      }
    }
    if (idx < 0) {
      return false;
    }
    const target = saved[idx];
    if (ownerId.trim().length === 0 || target.ownerId !== ownerId) {
      return false;
    }
    if (target.fileUrl.length > 0) {
      await LibraryRemote.delete(target.id, ownerId, target.fileUrl);
    }
    saved.splice(idx, 1);
    LibraryStore.saveSaved(saved);
    const path = target.filePath;
    if (path.length > 0) {
      try {
        fs.unlinkSync(path);
      } catch (err) {
      }
    }
    const cached = LibraryStore.localFile(target);
    if (cached !== path) {
      try {
        fs.unlinkSync(cached);
      } catch (err) {
      }
    }
    return true;
  }

  // ------------------------------------------------------------ 资料关联（圈子动态挂资料）

  static readonly LINK_PREFIX: string = 'unihub://library/';
  /** 圈子动态正文末尾的关联资料标记（存 Supabase 现有 content 字段，不改表结构） */
  static readonly LINK_MARK: string = '\n\n[unihub:library] ';

  /** 指向资料库内某份资料的站内链接 */
  static itemLink(id: string): string {
    return LibraryStore.LINK_PREFIX + id;
  }

  /** 取站内链接里的资料 id；不是站内链接返回空串 */
  static linkItemId(link: string): string {
    const s = link.trim();
    if (s.indexOf(LibraryStore.LINK_PREFIX) === 0) {
      return s.substring(LibraryStore.LINK_PREFIX.length).trim();
    }
    return '';
  }

  /** 按 id 在全部资料（本机上传 + 示例）里找一份 */
  static find(id: string): LibraryItem | null {
    if (id.length === 0) {
      return null;
    }
    const all = LibraryStore.list();
    for (let i = 0; i < all.length; i++) {
      if (all[i].id === id) {
        return all[i];
      }
    }
    return null;
  }

  /** 给圈子动态正文挂上关联资料（id 为空表示不挂；重复调用先去掉旧标记） */
  static attachLink(content: string, id: string, title: string): string {
    const split = LibraryStore.splitLink(content);
    const body = split.body.trim();
    const cleanId = id.trim();
    if (cleanId.length === 0) {
      return body;
    }
    const safeTitle = title.replace(new RegExp('[\\r\\n]+', 'g'), ' ').trim();
    return body + LibraryStore.LINK_MARK + safeTitle + ' | ' + LibraryStore.itemLink(cleanId);
  }

  /** 把动态正文拆成纯正文 + 关联资料 id/标题；没有标记时原样返回 */
  static splitLink(content: string): LinkedContent {
    const idx = content.lastIndexOf(LibraryStore.LINK_MARK);
    if (idx < 0) {
      return new LinkedContent(content, '', '');
    }
    const tail = content.substring(idx + LibraryStore.LINK_MARK.length);
    const sep = tail.lastIndexOf(' | ');
    if (sep < 0) {
      return new LinkedContent(content, '', '');
    }
    const title = tail.substring(0, sep).trim();
    const id = LibraryStore.linkItemId(tail.substring(sep + 3));
    if (id.length === 0) {
      return new LinkedContent(content, '', '');
    }
    return new LinkedContent(content.substring(0, idx), id, title.length > 0 ? title : '资料库资料');
  }

  /**
   * 把 DocumentPicker 返回的 URI（或普通路径）分块复制到沙箱目标文件。
   * 返回实际写入字节数；来源打不开 / 写入失败时抛 Error（带 errno 信息）。
   */
  private static copyUriTo(sourceUri: string, dest: string): number {
    const src = fs.openSync(sourceUri, fs.OpenMode.READ_ONLY);
    try {
      const dst = fs.openSync(dest,
        fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      try {
        const buf = new ArrayBuffer(256 * 1024);
        let total = 0;
        while (true) {
          const n = fs.readSync(src.fd, buf);
          if (n <= 0) {
            break;
          }
          const chunk = buf.slice(0, n);
          let written = 0;
          while (written < n) {
            const w = fs.writeSync(dst.fd, written === 0 ? chunk : buf.slice(written, n));
            if (w <= 0) {
              break;
            }
            written += w;
          }
          total += written;
        }
        return total;
      } finally {
        fs.closeSync(dst);
      }
    } finally {
      fs.closeSync(src);
    }
  }

  // ------------------------------------------------------------ 展示辅助

  /** 扩展名（大写，最多 4 个字符） */
  static extOf(fileName: string): string {
    const i = fileName.lastIndexOf('.');
    if (i < 0 || i >= fileName.length - 1) {
      return 'FILE';
    }
    const e = fileName.substring(i + 1).toUpperCase();
    return e.length > 4 ? e.substring(0, 4) : e;
  }

  /** 扩展名对应的色板索引（TINT_BG / TINT_FG） */
  static extTint(fileName: string): number {
    const e = LibraryStore.extOf(fileName);
    if (e === 'PDF') {
      return 3;
    }
    if (e === 'DOC' || e === 'DOCX') {
      return 0;
    }
    if (e === 'PPT' || e === 'PPTX') {
      return 2;
    }
    if (e === 'XLS' || e === 'XLSX') {
      return 4;
    }
    if (e === 'ZIP' || e === 'RAR' || e === '7Z') {
      return 1;
    }
    if (e === 'PNG' || e === 'JPG' || e === 'JPEG' || e === 'GIF') {
      return 5;
    }
    return 0;
  }

  /** 学科门类对应的色板索引 */
  static categoryTint(category: string): number {
    const i = LibraryStore.CATEGORIES.indexOf(category);
    return i >= 0 ? i % 6 : 0;
  }

  static mimeOf(fileName: string): string {
    const e = LibraryStore.extOf(fileName);
    if (e === 'PDF') {
      return 'application/pdf';
    }
    if (e === 'PNG') {
      return 'image/png';
    }
    if (e === 'JPG' || e === 'JPEG') {
      return 'image/jpeg';
    }
    if (e === 'GIF') {
      return 'image/gif';
    }
    if (e === 'TXT' || e === 'MD') {
      return 'text/plain';
    }
    if (e === 'DOC') {
      return 'application/msword';
    }
    if (e === 'DOCX') {
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    }
    if (e === 'PPT') {
      return 'application/vnd.ms-powerpoint';
    }
    if (e === 'PPTX') {
      return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
    }
    if (e === 'XLS') {
      return 'application/vnd.ms-excel';
    }
    if (e === 'XLSX') {
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    }
    if (e === 'ZIP') {
      return 'application/zip';
    }
    return 'application/octet-stream';
  }

  static sizeText(bytes: number): string {
    if (bytes <= 0) {
      return '—';
    }
    if (bytes < 1024) {
      return bytes + ' B';
    }
    if (bytes < MB) {
      return (bytes / 1024).toFixed(1) + ' KB';
    }
    return (bytes / MB).toFixed(1) + ' MB';
  }

  static timeText(ms: number): string {
    if (ms <= 0) {
      return '';
    }
    const diff = Date.now() - ms;
    if (diff >= 0 && diff < 60000) {
      return '刚刚';
    }
    if (diff >= 0 && diff < 3600000) {
      return Math.floor(diff / 60000) + ' 分钟前';
    }
    if (diff >= 0 && diff < DAY) {
      return Math.floor(diff / 3600000) + ' 小时前';
    }
    const d = new Date(ms);
    const now = new Date();
    if (d.getFullYear() === now.getFullYear()) {
      return (d.getMonth() + 1) + '月' + d.getDate() + '日';
    }
    return d.getFullYear() + '年' + (d.getMonth() + 1) + '月' + d.getDate() + '日';
  }

  /** 从 DocumentPicker 返回的 URI 里取文件名 */
  static fileNameFromUri(uri: string): string {
    let s = uri;
    const q = s.indexOf('?');
    if (q >= 0) {
      s = s.substring(0, q);
    }
    const slash = s.lastIndexOf('/');
    if (slash >= 0) {
      s = s.substring(slash + 1);
    }
    try {
      return decodeURIComponent(s);
    } catch (err) {
      return s;
    }
  }

  /** 读取待上传文件的大小（失败返回 0） */
  static sourceSize(uri: string): number {
    try {
      const f = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      try {
        return fs.statSync(f.fd).size;
      } finally {
        fs.closeSync(f);
      }
    } catch (err) {
      return 0;
    }
  }
}
