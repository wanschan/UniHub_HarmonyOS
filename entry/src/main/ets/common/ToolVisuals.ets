import { HomeGroups } from '../data/HomeGroups';
import { Plugins } from '../data/Plugins';

/** 工具入口展示信息（对应 Android ToolVisuals）：标题 / 图标 / 配色 */
export class ToolVisuals {
  static title(id: string): string {
    const n = Plugins.nameOf(id);
    if (n !== id) {
      return n;
    }
    return HomeGroups.title(id);
  }

  /** 图标基名（对应 ToolVisuals.iconRes） */
  private static baseOf(id: string): string {
    if (id === HomeGroups.ITEM_VPN) { return 'ic_tool_shield'; }
    if (id === HomeGroups.ITEM_MATERIALS) { return 'ic_service_material'; }
    if (id === HomeGroups.ITEM_PACKAGE) { return 'ic_tool_package'; }
    if (id === HomeGroups.ITEM_MAP) { return 'ic_tool_map'; }
    if (id === HomeGroups.ITEM_GEO) { return 'ic_tool_geo'; }
    if (id === HomeGroups.ITEM_GRADES) { return 'ic_service_grades'; }
    if (id === HomeGroups.ITEM_CALENDAR) { return 'ic_service_calendar'; }
    if (id === HomeGroups.ITEM_ROOMS) { return 'ic_service_room'; }
    if (id === HomeGroups.ITEM_BROWSER) { return 'ic_course'; }
    if (id === Plugins.ID_LOCK) { return 'ic_tool_lock'; }
    if (id === Plugins.ID_MAP) { return 'ic_tool_map'; }
    if (id === Plugins.ID_PICKUP) { return 'ic_tool_package'; }
    if (id === Plugins.ID_TAOBAO_PICKUP) { return 'ic_tool_package'; }
    if (id === Plugins.ID_DEVTEST) { return 'ic_course'; }
    if (id === Plugins.ID_HOMEWORK) { return 'ic_service_homework'; }
    if (id === Plugins.ID_VIRTUALLOCATION) { return 'ic_tool_geo'; }
    if (id === Plugins.ID_LIBRARY) { return 'ic_library'; }
    return 'ic_tool_map';
  }

  /** 配色索引 0..5：蓝 / 紫 / 沙 / 陶 / 鼠尾草 / 玫瑰（对应 TINT_BG 顺序） */
  static tint(id: string): number {
    if (id === HomeGroups.ITEM_VPN) { return 3; }
    if (id === HomeGroups.ITEM_MATERIALS) { return 1; }
    if (id === HomeGroups.ITEM_PACKAGE) { return 2; }
    if (id === HomeGroups.ITEM_MAP) { return 0; }
    if (id === HomeGroups.ITEM_GEO) { return 4; }
    if (id === HomeGroups.ITEM_GRADES) { return 0; }
    if (id === HomeGroups.ITEM_CALENDAR) { return 4; }
    if (id === HomeGroups.ITEM_ROOMS) { return 2; }
    if (id === HomeGroups.ITEM_BROWSER) { return 0; }
    if (id === Plugins.ID_LOCK) { return 1; }
    if (id === Plugins.ID_MAP) { return 0; }
    if (id === Plugins.ID_PICKUP) { return 2; }
    if (id === Plugins.ID_TAOBAO_PICKUP) { return 3; }
    if (id === Plugins.ID_DEVTEST) { return 4; }
    if (id === Plugins.ID_HOMEWORK) { return 2; }
    if (id === Plugins.ID_VIRTUALLOCATION) { return 3; }
    if (id === Plugins.ID_LIBRARY) { return 4; }
    return 0;
  }

  private static resOf(base: string, t: number): Resource {
    if (base === 'ic_tool_shield') {
      if (t === 0) { return $r('app.media.ic_tool_shield_t0'); }
      if (t === 1) { return $r('app.media.ic_tool_shield_t1'); }
      if (t === 2) { return $r('app.media.ic_tool_shield_t2'); }
      if (t === 3) { return $r('app.media.ic_tool_shield_t3'); }
      if (t === 4) { return $r('app.media.ic_tool_shield_t4'); }
      if (t === 5) { return $r('app.media.ic_tool_shield_t5'); }
      return $r('app.media.ic_tool_shield_t0');
    }
    if (base === 'ic_service_material') {
      if (t === 0) { return $r('app.media.ic_service_material_t0'); }
      if (t === 1) { return $r('app.media.ic_service_material_t1'); }
      if (t === 2) { return $r('app.media.ic_service_material_t2'); }
      if (t === 3) { return $r('app.media.ic_service_material_t3'); }
      if (t === 4) { return $r('app.media.ic_service_material_t4'); }
      if (t === 5) { return $r('app.media.ic_service_material_t5'); }
      return $r('app.media.ic_service_material_t0');
    }
    if (base === 'ic_tool_package') {
      if (t === 0) { return $r('app.media.ic_tool_package_t0'); }
      if (t === 1) { return $r('app.media.ic_tool_package_t1'); }
      if (t === 2) { return $r('app.media.ic_tool_package_t2'); }
      if (t === 3) { return $r('app.media.ic_tool_package_t3'); }
      if (t === 4) { return $r('app.media.ic_tool_package_t4'); }
      if (t === 5) { return $r('app.media.ic_tool_package_t5'); }
      return $r('app.media.ic_tool_package_t0');
    }
    if (base === 'ic_tool_map') {
      if (t === 0) { return $r('app.media.ic_tool_map_t0'); }
      if (t === 1) { return $r('app.media.ic_tool_map_t1'); }
      if (t === 2) { return $r('app.media.ic_tool_map_t2'); }
      if (t === 3) { return $r('app.media.ic_tool_map_t3'); }
      if (t === 4) { return $r('app.media.ic_tool_map_t4'); }
      if (t === 5) { return $r('app.media.ic_tool_map_t5'); }
      return $r('app.media.ic_tool_map_t0');
    }
    if (base === 'ic_tool_geo') {
      if (t === 0) { return $r('app.media.ic_tool_geo_t0'); }
      if (t === 1) { return $r('app.media.ic_tool_geo_t1'); }
      if (t === 2) { return $r('app.media.ic_tool_geo_t2'); }
      if (t === 3) { return $r('app.media.ic_tool_geo_t3'); }
      if (t === 4) { return $r('app.media.ic_tool_geo_t4'); }
      if (t === 5) { return $r('app.media.ic_tool_geo_t5'); }
      return $r('app.media.ic_tool_geo_t0');
    }
    if (base === 'ic_service_grades') {
      if (t === 0) { return $r('app.media.ic_service_grades_t0'); }
      if (t === 1) { return $r('app.media.ic_service_grades_t1'); }
      if (t === 2) { return $r('app.media.ic_service_grades_t2'); }
      if (t === 3) { return $r('app.media.ic_service_grades_t3'); }
      if (t === 4) { return $r('app.media.ic_service_grades_t4'); }
      if (t === 5) { return $r('app.media.ic_service_grades_t5'); }
      return $r('app.media.ic_service_grades_t0');
    }
    if (base === 'ic_service_calendar') {
      if (t === 0) { return $r('app.media.ic_service_calendar_t0'); }
      if (t === 1) { return $r('app.media.ic_service_calendar_t1'); }
      if (t === 2) { return $r('app.media.ic_service_calendar_t2'); }
      if (t === 3) { return $r('app.media.ic_service_calendar_t3'); }
      if (t === 4) { return $r('app.media.ic_service_calendar_t4'); }
      if (t === 5) { return $r('app.media.ic_service_calendar_t5'); }
      return $r('app.media.ic_service_calendar_t0');
    }
    if (base === 'ic_service_room') {
      if (t === 0) { return $r('app.media.ic_service_room_t0'); }
      if (t === 1) { return $r('app.media.ic_service_room_t1'); }
      if (t === 2) { return $r('app.media.ic_service_room_t2'); }
      if (t === 3) { return $r('app.media.ic_service_room_t3'); }
      if (t === 4) { return $r('app.media.ic_service_room_t4'); }
      if (t === 5) { return $r('app.media.ic_service_room_t5'); }
      return $r('app.media.ic_service_room_t0');
    }
    if (base === 'ic_course') {
      if (t === 0) { return $r('app.media.ic_course_t0'); }
      if (t === 1) { return $r('app.media.ic_course_t1'); }
      if (t === 2) { return $r('app.media.ic_course_t2'); }
      if (t === 3) { return $r('app.media.ic_course_t3'); }
      if (t === 4) { return $r('app.media.ic_course_t4'); }
      if (t === 5) { return $r('app.media.ic_course_t5'); }
      return $r('app.media.ic_course_t0');
    }
    if (base === 'ic_tool_lock') {
      if (t === 0) { return $r('app.media.ic_tool_lock_t0'); }
      if (t === 1) { return $r('app.media.ic_tool_lock_t1'); }
      if (t === 2) { return $r('app.media.ic_tool_lock_t2'); }
      if (t === 3) { return $r('app.media.ic_tool_lock_t3'); }
      if (t === 4) { return $r('app.media.ic_tool_lock_t4'); }
      if (t === 5) { return $r('app.media.ic_tool_lock_t5'); }
      return $r('app.media.ic_tool_lock_t0');
    }
    if (base === 'ic_library') {
      if (t === 0) { return $r('app.media.ic_library_t0'); }
      if (t === 1) { return $r('app.media.ic_library_t1'); }
      if (t === 2) { return $r('app.media.ic_library_t2'); }
      if (t === 3) { return $r('app.media.ic_library_t3'); }
      if (t === 4) { return $r('app.media.ic_library_t4'); }
      if (t === 5) { return $r('app.media.ic_library_t5'); }
      return $r('app.media.ic_library_t0');
    }
    if (base === 'ic_service_homework') {
      if (t === 0) { return $r('app.media.ic_service_homework_t0'); }
      if (t === 1) { return $r('app.media.ic_service_homework_t1'); }
      if (t === 2) { return $r('app.media.ic_service_homework_t2'); }
      if (t === 3) { return $r('app.media.ic_service_homework_t3'); }
      if (t === 4) { return $r('app.media.ic_service_homework_t4'); }
      if (t === 5) { return $r('app.media.ic_service_homework_t5'); }
      return $r('app.media.ic_service_homework_t0');
    }
    return $r('app.media.ic_tool_map_t0');
  }

  /** 按 id + 配色索引取预着色 SVG 图标 */
  static icon(id: string, tintIdx: number): Resource {
    return ToolVisuals.resOf(ToolVisuals.baseOf(id), tintIdx);
  }
}
