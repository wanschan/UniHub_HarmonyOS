import { Plugins } from '../data/Plugins';
import { PluginRepo } from '../data/PluginRepo';
import { go, goWith, toast } from './Ui';

/** 插件 id → 原生页面路径；空串表示走 WebPlugin 宿主 */
export function nativePageOf(id: string): string {
  if (id === Plugins.ID_GRADES) {
    return 'pages/Grades';
  }
  if (id === Plugins.ID_HOMEWORK) {
    return 'pages/Homework';
  }
  if (id === Plugins.ID_MAP) {
    return 'pages/CampusMap';
  }
  if (id === Plugins.ID_PICKUP) {
    return 'pages/PickupCode';
  }
  if (id === Plugins.ID_TAOBAO_PICKUP) {
    return 'pages/TaobaoPickupCode';
  }
  if (id === 'calendar') {
    return 'pages/Calendar';
  }
  if (id === 'rooms') {
    return 'pages/EmptyRoom';
  }
  if (id === 'materials') {
    return 'pages/Materials';
  }
  if (id === 'browser') {
    return 'pages/Browser';
  }
  if (id === 'geo' || id === Plugins.ID_VIRTUALLOCATION) {
    return 'pages/VirtualLocation';
  }
  if (id === Plugins.ID_LOCK) {
    return 'pages/SmartLock';
  }
  if (id === Plugins.ID_DEVTEST) {
    return 'pages/DevTest';
  }
  if (id === Plugins.ID_LIBRARY) {
    return 'pages/Library';
  }
  return '';
}

/** 工具入口路由：id → 目标页面（对应 Android ItemRouter） */
export function openItem(id: string): void {
  if (Plugins.isRemote(id) && PluginRepo.hasLocal(id)) {
    const native = nativePageOf(id);
    if (native.length > 0) {
      go(native);
    } else {
      goWith('pages/WebPlugin', { 'id': id });
    }
    return;
  }
  if (id === 'vpn') {
    goWith('pages/Browser', { 'url': 'https://vpn.czjtu.edu.cn' });
    return;
  }
  if (id === 'package') {
    toast('取件码 · 即将开放');
    return;
  }
  const page = nativePageOf(id);
  if (page.length > 0) {
    go(page);
    return;
  }
  toast('功能即将开放');
}
