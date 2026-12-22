import { LibraryStore } from './LibraryStore';

/** 拆出动态里的地点信息：body 为不含地点标记的正文，place 为空串表示没挂地点 */
export class PlacedContent {
  body: string;
  place: string;

  constructor(body: string, place: string) {
    this.body = body;
    this.place = place;
  }
}

/**
 * 圈子动态的「地点」标记（对应 Android PlaceStore）：
 * 不改 Supabase 表结构，地点以标记写进 content 字段，与 LibraryStore 的资料标记共存。
 * content 固定顺序：正文 → [unihub:place] 地点 → [unihub:library] 资料。
 */
export class PlaceStore {
  static readonly PLACE_MARK: string = '\n\n[unihub:place] ';
  private static readonly NEXT_MARK: string = '\n\n[unihub:';

  /** 美食探店常用的地点快捷项；用户也可以自己输入 */
  static readonly SUGGESTIONS: string[] = [
    '一食堂', '二食堂', '三食堂', '校内美食街', '东门小吃街', '图书馆咖啡厅'
  ];

  /** 给正文挂上地点标记；place 为空则只去掉旧标记。地点永远插在资料标记之前。 */
  static attachPlace(content: string, place: string): string {
    const body = PlaceStore.splitPlace(content).body.trim();
    const clean = place.replace(new RegExp('[\\r\\n]+', 'g'), ' ').trim();
    if (clean.length === 0) {
      return body;
    }
    const linkIdx = body.lastIndexOf(LibraryStore.LINK_MARK);
    if (linkIdx >= 0) {
      return body.substring(0, linkIdx).trimEnd() + PlaceStore.PLACE_MARK + clean + body.substring(linkIdx);
    }
    return body + PlaceStore.PLACE_MARK + clean;
  }

  /** 拆出正文与地点；没有标记时 place 为空。保留后面的资料标记不动。 */
  static splitPlace(content: string): PlacedContent {
    const idx = content.lastIndexOf(PlaceStore.PLACE_MARK);
    if (idx < 0) {
      return new PlacedContent(content, '');
    }
    const after = idx + PlaceStore.PLACE_MARK.length;
    let end = content.length;
    const next = content.indexOf(PlaceStore.NEXT_MARK, after);
    if (next >= 0) {
      end = next;
    }
    const place = content.substring(after, end).trim();
    const body = content.substring(0, idx) + content.substring(end);
    return new PlacedContent(body, place);
  }
}
