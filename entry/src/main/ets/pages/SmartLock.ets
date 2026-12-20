import { ble, access, constant } from '@kit.ConnectivityKit';
import { PageHeader } from '../views/PageHeader';
import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { pal } from '../common/Theme';
import { back, toast } from '../common/Ui';
import { Prefs } from '../common/Prefs';
import { AppCtx } from '../common/AppCtx';

const BLE_PERM: Permissions = 'ohos.permission.ACCESS_BLUETOOTH';
const FRAME_HANDSHAKE: string = '55AA0010';
const FRAME_UNLOCK: string = '55AAFF0B0000';
const FRAME_UNLOCK_V2: string = '55AAFF0B0001000A';
const LOCK_NAME_HINTS: string[] = ['lock', 'door', '锁', '天猫', 'tmall', 'tm', '智能', 'smart'];
const K_FAV: string = 'lock:fav';

/** 附近设备条目 */
class AdvEntry {
  deviceId: string;
  name: string;
  rssi: number;
  lockHint: boolean;

  constructor(deviceId: string, name: string, rssi: number) {
    this.deviceId = deviceId;
    this.name = name;
    this.rssi = rssi;
    this.lockHint = SmartLock.isLockHint(name, deviceId);
  }
}

/** 常用设备：MAC + 门锁名 + 开门码 + 写目标特征 */
class FavDevice {
  mac: string;
  name: string;
  code: string;
  writeUuid: string;

  constructor(mac: string, name: string, code: string, writeUuid: string) {
    this.mac = mac;
    this.name = name;
    this.code = code;
    this.writeUuid = writeUuid;
  }

  encode(): string {
    return this.mac + '|' + this.name + '|' + this.code + '|' + this.writeUuid;
  }
}

function validHexOrEmpty(raw: string): string {
  const clean = raw.trim();
  if (clean.length === 0 || clean.length % 2 !== 0) {
    return '';
  }
  for (let i = 0; i < clean.length; i++) {
    const ch = clean.charAt(i);
    const isNum = ch >= '0' && ch <= '9';
    const isUp = ch >= 'A' && ch <= 'F';
    const isLow = ch >= 'a' && ch <= 'f';
    if (!isNum && !isUp && !isLow) {
      return '';
    }
  }
  return clean.toUpperCase();
}

function hexToBuffer(hexStr: string): ArrayBuffer {
  const clean = validHexOrEmpty(hexStr);
  const out = new Uint8Array(Math.floor(clean.length / 2));
  for (let i = 0; i < out.length; i++) {
    out[i] = parseInt(clean.substring(i * 2, i * 2 + 2), 16);
  }
  return out.buffer;
}

function bytesToHex(buf: ArrayBuffer): string {
  const bytes = new Uint8Array(buf);
  if (bytes.length === 0) {
    return '(空)';
  }
  let s = '';
  for (let i = 0; i < bytes.length; i++) {
    const h = bytes[i].toString(16).toUpperCase();
    s += h.length === 1 ? '0' + h : h;
  }
  return s;
}

function shortUuid(uuid: string): string {
  const clean = uuid.replace(/-/g, '').toUpperCase();
  return clean.length > 8 ? clean.substring(clean.length - 8) : clean;
}

/** 智能门锁 BLE 测试台（对应 Android SmartLockActivity） */
@Entry
@Component
struct SmartLock {
  @StorageProp('isDark') isDark: boolean = false;

  @State statusTitle: string = '未连接';
  @State statusSub: string = '扫到 ~vTmallLock 就是宿舍门';
  @State scanning: boolean = false;
  @State targetLabel: string = '写目标：—';
  @State hexInput: string = '';
  @State onlyLock: boolean = false;
  @State devices: AdvEntry[] = [];
  @State favorites: FavDevice[] = [];
  @State logs: string[] = [];
  @State connected: boolean = false;

  private gatt: ble.GattClientDevice | null = null;
  private writable: ble.BLECharacteristic[] = [];
  private targetIndex: number = 0;
  private connectedId: string = '';
  private writeBusy: boolean = false;
  private pendingFrames: string[][] = [];
  private scanListening: boolean = false;

  aboutToAppear(): void {
    this.loadFav();
    this.logUi('就绪。连接后自动枚举全部特征值，不预设 UUID');
  }

  aboutToDisappear(): void {
    this.stopScan();
    this.closeGatt();
  }

  private ink(): string {
    return pal(this.isDark).ink;
  }

  private ink2(): string {
    return pal(this.isDark).ink2;
  }

  private ink3(): string {
    return pal(this.isDark).ink3;
  }

  private accent(): string {
    return pal(this.isDark).accent;
  }

  private card(): string {
    return pal(this.isDark).card;
  }

  private line(): string {
    return pal(this.isDark).line;
  }

  static isLockHint(name: string, deviceId: string): boolean {
    const lower = name.toLowerCase();
    for (let i = 0; i < LOCK_NAME_HINTS.length; i++) {
      if (lower.indexOf(LOCK_NAME_HINTS[i]) >= 0) {
        return true;
      }
    }
    return false;
  }

  private nowStr(): string {
    const d = new Date();
    const hh = d.getHours() < 10 ? '0' + d.getHours() : '' + d.getHours();
    const mm = d.getMinutes() < 10 ? '0' + d.getMinutes() : '' + d.getMinutes();
    const ss = d.getSeconds() < 10 ? '0' + d.getSeconds() : '' + d.getSeconds();
    return hh + ':' + mm + ':' + ss;
  }

  private logUi(msg: string): void {
    const line = '[' + this.nowStr() + '] ' + msg;
    const next: string[] = this.logs.concat([line]);
    if (next.length > 200) {
      next.splice(0, next.length - 200);
    }
    this.logs = next;
  }

  private loadFav(): void {
    const raw = Prefs.str(K_FAV, '');
    const out: FavDevice[] = [];
    if (raw.length > 0) {
      const parts = raw.split(';');
      for (let i = 0; i < parts.length; i++) {
        const seg = parts[i].split('|');
        if (seg.length >= 2 && seg[0].length > 0) {
          out.push(new FavDevice(
            seg[0],
            seg[1],
            seg.length > 2 ? seg[2] : '',
            seg.length > 3 ? seg[3] : ''
          ));
        }
      }
    }
    this.favorites = out;
  }

  private saveFav(): void {
    const parts: string[] = [];
    for (let i = 0; i < this.favorites.length; i++) {
      parts.push(this.favorites[i].encode());
    }
    Prefs.putStr(K_FAV, parts.join(';'));
  }

  private isFav(mac: string): boolean {
    for (let i = 0; i < this.favorites.length; i++) {
      if (this.favorites[i].mac === mac) {
        return true;
      }
    }
    return false;
  }

  private favOf(mac: string): FavDevice | null {
    for (let i = 0; i < this.favorites.length; i++) {
      if (this.favorites[i].mac === mac) {
        return this.favorites[i];
      }
    }
    return null;
  }

  private async ensurePermission(): Promise<boolean> {
    const ctx = AppCtx.get();
    if (ctx === null) {
      return true;
    }
    try {
      const at = abilityAccessCtrl.createAtManager();
      const res = await at.requestPermissionsFromUser(ctx, [BLE_PERM]);
      return res.authResults.length > 0 && res.authResults[0] === 0;
    } catch (e) {
      return false;
    }
  }

  private bluetoothOn(): boolean {
    try {
      return access.getState() === access.BluetoothState.STATE_ON;
    } catch (e) {
      return false;
    }
  }

  private onScanTap(): void {
    if (this.scanning) {
      this.stopScan();
      return;
    }
    this.startScanFlow();
  }

  private async startScanFlow(): Promise<void> {
    const granted = await this.ensurePermission();
    if (!granted) {
      this.logUi('权限被拒绝，无法扫描 BLE');
      toast('需要蓝牙权限');
      return;
    }
    if (!this.bluetoothOn()) {
      this.logUi('蓝牙未开启，请打开系统蓝牙后重试');
      this.statusTitle = '蓝牙未开启';
      this.statusSub = '';
      return;
    }
    this.startScan();
  }

  private startScan(): void {
    if (this.scanning) {
      return;
    }
    try {
      if (!this.scanListening) {
        ble.on('BLEDeviceFind', (results: ble.ScanResult[]) => {
          this.onScanResults(results);
        });
        this.scanListening = true;
      }
      const opts: ble.ScanOptions = {
        interval: 500,
        dutyMode: ble.ScanDuty.SCAN_MODE_LOW_POWER,
        matchMode: ble.MatchMode.MATCH_MODE_AGGRESSIVE
      };
      ble.startBLEScan([], opts);
      this.scanning = true;
      this.statusTitle = '扫描中';
      this.statusSub = '宿舍门锁会标 ⭐';
      this.logUi('开始扫描…');
    } catch (e) {
      const err = e as Error;
      this.logUi('扫描失败：' + err.message);
      this.scanning = false;
    }
  }

  private onScanResults(results: ble.ScanResult[]): void {
    if (!this.scanning || results.length === 0) {
      return;
    }
    let changed = false;
    const next: AdvEntry[] = this.devices.slice();
    for (let i = 0; i < results.length; i++) {
      const r = results[i];
      if (r.deviceId.length === 0) {
        continue;
      }
      let idx = -1;
      for (let j = 0; j < next.length; j++) {
        if (next[j].deviceId === r.deviceId) {
          idx = j;
          break;
        }
      }
      const name = r.deviceName !== undefined && r.deviceName.length > 0 ? r.deviceName : '';
      if (idx >= 0) {
        const old = next[idx];
        if (old.rssi !== r.rssi || (name.length > 0 && old.name !== name)) {
          next[idx] = new AdvEntry(r.deviceId, name.length > 0 ? name : old.name, r.rssi);
          changed = true;
        }
      } else {
        next.push(new AdvEntry(r.deviceId, name, r.rssi));
        changed = true;
      }
    }
    if (changed) {
      this.devices = next;
    }
  }

  private stopScan(): void {
    if (!this.scanning) {
      return;
    }
    this.scanning = false;
    try {
      ble.stopBLEScan();
    } catch (e) {
    }
    this.logUi('停止扫描');
  }

  private closeGatt(): void {
    const g = this.gatt;
    this.gatt = null;
    this.connected = false;
    this.connectedId = '';
    this.writable = [];
    this.targetIndex = 0;
    this.targetLabel = '写目标：—';
    this.pendingFrames = [];
    this.writeBusy = false;
    if (g !== null) {
      try {
        g.disconnect();
      } catch (e) {
      }
      try {
        g.close();
      } catch (e) {
      }
    }
  }

  private connectTo(entry: AdvEntry): void {
    this.stopScan();
    this.closeGatt();
    this.statusTitle = '连接中';
    this.statusSub = entry.name.length > 0 ? entry.name : entry.deviceId;
    this.logUi('连接 ' + (entry.name.length > 0 ? entry.name : '(未知)') + ' ' + entry.deviceId);
    try {
      const g = ble.createGattClientDevice(entry.deviceId);
      this.gatt = g;
      this.connectedId = entry.deviceId;
      g.on('BLEConnectionStateChange', (state: ble.BLEConnectionChangeState) => {
        if (state.state === constant.ProfileConnectionState.STATE_CONNECTED) {
          this.logUi('已连接，发现服务…');
          this.statusTitle = '已连接';
          this.statusSub = '发现服务中…';
          this.connected = true;
          this.discover(g);
        } else if (state.state === constant.ProfileConnectionState.STATE_DISCONNECTED) {
          this.logUi('已断开');
          this.connected = false;
          this.statusTitle = '未连接';
          this.statusSub = '连接已断开';
          this.writable = [];
          this.targetLabel = '写目标：—';
          this.pendingFrames = [];
          this.writeBusy = false;
        }
      });
      g.on('BLECharacteristicChange', (c: ble.BLECharacteristic) => {
        this.logUi('← ' + shortUuid(c.characteristicUuid) + ' ' + bytesToHex(c.characteristicValue));
      });
      g.connect();
    } catch (e) {
      const err = e as Error;
      this.logUi('连接失败：' + err.message);
      this.statusTitle = '连接失败';
      this.statusSub = err.message;
    }
  }

  private supportsWrite(c: ble.BLECharacteristic): boolean {
    const p = c.properties;
    if (p === undefined) {
      return false;
    }
    return p.write === true || p.writeNoResponse === true;
  }

  private supportsNotify(c: ble.BLECharacteristic): boolean {
    const p = c.properties;
    if (p === undefined) {
      return false;
    }
    return p.notify === true || p.indicate === true;
  }

  private async discover(g: ble.GattClientDevice): Promise<void> {
    try {
      const services = await g.getServices();
      this.logUi('服务发现完成，共 ' + services.length + ' 个服务');
      const writable: ble.BLECharacteristic[] = [];
      let notifyChar: ble.BLECharacteristic | null = null;
      for (let i = 0; i < services.length; i++) {
        const svc = services[i];
        this.logUi('服务 ' + shortUuid(svc.serviceUuid));
        const chars = svc.characteristics;
        for (let j = 0; j < chars.length; j++) {
          const c = chars[j];
          const p = c.properties;
          let flags = '';
          if (p !== undefined) {
            if (p.write === true) {
              flags += 'W';
            }
            if (p.writeNoResponse === true) {
              flags += 'w';
            }
            if (p.notify === true) {
              flags += 'N';
            }
            if (p.indicate === true) {
              flags += 'I';
            }
            if (p.read === true) {
              flags += 'R';
            }
          }
          this.logUi('  ' + shortUuid(c.characteristicUuid) + ' [' + flags + ']');
          if (this.supportsWrite(c)) {
            writable.push(c);
          }
          if (notifyChar === null && this.supportsNotify(c)) {
            notifyChar = c;
          }
        }
      }
      this.writable = writable;
      if (writable.length === 0) {
        this.logUi('没有任何可写特征值——这台设备接不了指令');
        this.statusTitle = '已连接 · 无可写特征';
        this.statusSub = '可能需要先配对/绑定，或这不是锁';
        return;
      }
      if (notifyChar !== null) {
        try {
          await g.setCharacteristicChangeNotification(notifyChar, true);
          this.logUi('已订阅通知特征 ' + shortUuid(notifyChar.characteristicUuid));
        } catch (e) {
          const err = e as Error;
          this.logUi('订阅通知失败：' + err.message);
        }
      }
      this.targetIndex = 0;
      this.updateTargetLabel();
      this.statusTitle = '已连接 · 测试台就绪';
      this.statusSub = '目标特征已选第一个可写项，可发帧';
      this.logUi('可写特征 ' + writable.length + ' 个，默认写第一个；用「切换特征」换目标');
    } catch (e) {
      const err = e as Error;
      this.logUi('服务发现失败：' + err.message);
    }
  }

  private updateTargetLabel(): void {
    if (this.writable.length === 0) {
      this.targetLabel = '写目标：—';
      return;
    }
    this.targetLabel = '写目标 ' + (this.targetIndex + 1) + '/' + this.writable.length + '：' +
      shortUuid(this.writable[this.targetIndex].characteristicUuid);
  }

  private cycleTarget(): void {
    if (this.writable.length === 0) {
      this.logUi('还没有可写特征（未连接）');
      return;
    }
    this.targetIndex = (this.targetIndex + 1) % this.writable.length;
    this.updateTargetLabel();
    this.logUi('写目标切到 ' + shortUuid(this.writable[this.targetIndex].characteristicUuid));
  }

  private writeFrame(hexStr: string, tag: string): void {
    const clean = validHexOrEmpty(hexStr);
    if (clean.length === 0) {
      this.logUi('hex 格式不对：' + hexStr);
      return;
    }
    if (this.gatt === null || this.writable.length === 0) {
      this.logUi('未连接或没有可写特征，无法发送「' + tag + '」');
      return;
    }
    this.pendingFrames = this.pendingFrames.concat([[clean, tag]]);
    this.pumpWrite();
  }

  private async pumpWrite(): Promise<void> {
    if (this.writeBusy) {
      return;
    }
    const g = this.gatt;
    if (g === null || this.writable.length === 0) {
      this.pendingFrames = [];
      return;
    }
    if (this.pendingFrames.length === 0) {
      return;
    }
    const item = this.pendingFrames[0];
    this.pendingFrames = this.pendingFrames.slice(1);
    const frame = item[0];
    const tag = item[1];
    const target = this.writable[this.targetIndex];
    const buf = hexToBuffer(frame);
    target.characteristicValue = buf;
    const p = target.properties;
    const writeType = p !== undefined && p.write === true ?
      ble.GattWriteType.WRITE : ble.GattWriteType.WRITE_NO_RESPONSE;
    this.writeBusy = true;
    this.logUi('→ [' + tag + '] ' + shortUuid(target.characteristicUuid) + ' ' + frame);
    try {
      await g.writeCharacteristicValue(target, writeType);
      this.logUi('写 ' + shortUuid(target.characteristicUuid) + ' 成功');
    } catch (e) {
      const err = e as Error;
      this.logUi('写失败：' + err.message);
    }
    this.writeBusy = false;
    if (this.pendingFrames.length > 0) {
      this.pumpWrite();
    }
  }

  private sendHexInput(): void {
    const text = this.hexInput.trim();
    if (text.length === 0) {
      this.logUi('hex 输入为空');
      return;
    }
    if (validHexOrEmpty(text).length === 0) {
      this.logUi('hex 格式不对：' + text);
      return;
    }
    this.writeFrame(text, '自定义');
  }

  private saveCode(): void {
    const code = validHexOrEmpty(this.hexInput);
    if (code.length === 0) {
      this.logUi('存码失败：hex 为空或格式不对');
      toast('先输入合法的 hex 开门码');
      return;
    }
    if (this.connectedId.length === 0) {
      this.logUi('存码失败：还没连接设备');
      toast('先连接门锁再存码');
      return;
    }
    const idx = this.favIndex(this.connectedId);
    if (idx < 0) {
      this.logUi('存码失败：' + this.connectedId + ' 不是常用设备');
      toast('先长按附近设备把它设为常用');
      return;
    }
    const old = this.favorites[idx];
    let writeUuid = old.writeUuid;
    if (this.writable.length > 0) {
      writeUuid = this.writable[this.targetIndex].characteristicUuid;
    }
    const next = this.favorites.slice();
    next[idx] = new FavDevice(old.mac, old.name, code, writeUuid);
    this.favorites = next;
    this.saveFav();
    this.logUi('已为「' + old.name + '」保存开门码 ' + code);
    toast('开门码已保存，下次一键开门直接用');
  }

  private favIndex(mac: string): number {
    for (let i = 0; i < this.favorites.length; i++) {
      if (this.favorites[i].mac === mac) {
        return i;
      }
    }
    return -1;
  }

  private toggleFavorite(entry: AdvEntry): void {
    const idx = this.favIndex(entry.deviceId);
    if (idx >= 0) {
      const next = this.favorites.slice();
      next.splice(idx, 1);
      this.favorites = next;
      this.saveFav();
      toast('已移出常用设备');
      return;
    }
    const name = entry.name.length > 0 ? entry.name : '门锁';
    const code = validHexOrEmpty(this.hexInput);
    let writeUuid = '';
    if (this.writable.length > 0) {
      writeUuid = this.writable[this.targetIndex].characteristicUuid;
    }
    this.favorites = this.favorites.concat([new FavDevice(entry.deviceId, name, code, writeUuid)]);
    this.saveFav();
    this.logUi('已固定「' + name + '」' + (code.length > 0 ? ' 并保存开门码 ' + code : ''));
    toast(code.length > 0 ? '已固定并保存开门码' : '已固定「' + name + '」到常用设备');
  }

  private removeFavorite(mac: string): void {
    const idx = this.favIndex(mac);
    if (idx < 0) {
      return;
    }
    const next = this.favorites.slice();
    next.splice(idx, 1);
    this.favorites = next;
    this.saveFav();
    toast('已移出常用设备');
  }

  private unlockFavorite(fav: FavDevice): void {
    if (this.connected && this.connectedId === fav.mac && this.writable.length > 0) {
      if (fav.writeUuid.length > 0) {
        for (let i = 0; i < this.writable.length; i++) {
          if (this.writable[i].characteristicUuid === fav.writeUuid) {
            this.targetIndex = i;
            this.updateTargetLabel();
            break;
          }
        }
      }
      this.writeFrame(fav.code.length > 0 ? fav.code : FRAME_UNLOCK, '一键开门');
      return;
    }
    this.connectTo(new AdvEntry(fav.mac, fav.name, 0));
  }

  private visibleDevices(): AdvEntry[] {
    const out: AdvEntry[] = [];
    for (let i = 0; i < this.devices.length; i++) {
      if (!this.onlyLock || this.devices[i].lockHint) {
        out.push(this.devices[i]);
      }
    }
    out.sort((a: AdvEntry, b: AdvEntry) => {
      if (a.lockHint !== b.lockHint) {
        return a.lockHint ? -1 : 1;
      }
      return b.rssi - a.rssi;
    });
    return out;
  }

  @Builder
  actionBtn(label: string, act: number) {
    Text(label)
      .fontSize(12.5)
      .fontColor(this.ink())
      .textAlign(TextAlign.Center)
      .height(40)
      .layoutWeight(1)
      .borderRadius(11)
      .border({ width: 1.4, color: this.ink() })
      .onClick(() => {
        if (act === 0) {
          this.onScanTap();
        } else if (act === 1) {
          this.writeFrame(FRAME_HANDSHAKE, '握手');
        } else if (act === 2) {
          this.writeFrame(FRAME_UNLOCK, '开门0B');
        } else if (act === 3) {
          this.writeFrame(FRAME_UNLOCK_V2, '开门0B10');
        } else if (act === 4) {
          this.cycleTarget();
        } else if (act === 5) {
          this.sendHexInput();
        } else if (act === 6) {
          this.saveCode();
        }
      })
  }

  build() {
    Column() {
      PageHeader({ title: '智能门锁', subtitle: 'BLE 测试台 · 枚举特征 + 自由发帧' })
      Scroll() {
        Column() {
          // 状态卡
          Column() {
            Text('LOCK · BLE TEST')
              .fontSize(10)
              .letterSpacing(2)
              .fontColor('#99FFFFFF')
            Text(this.statusTitle)
              .fontSize(26)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .margin({ top: 6 })
            Text(this.statusSub)
              .fontSize(11)
              .fontColor('#99FFFFFF')
              .margin({ top: 8 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(20)
          .backgroundColor('#15171C')
          .borderRadius(20)
          .margin({ top: 14 })

          // 按钮
          Row() {
            this.actionBtn(this.scanning ? '停止扫描' : '开始扫描', 0)
            Blank().width(8)
            this.actionBtn('握手', 1)
            Blank().width(8)
            this.actionBtn('开门 0B', 2)
          }
          .width('100%')
          .margin({ top: 14 })

          // 写目标
          Row() {
            Text(this.targetLabel)
              .fontSize(11.5)
              .fontColor(this.ink2())
              .layoutWeight(1)
            Text('切换特征')
              .fontSize(12)
              .fontColor(this.ink())
              .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .borderRadius(11)
              .border({ width: 1.2, color: this.ink() })
              .onClick(() => {
                this.cycleTarget();
              })
            Text('开门0B10')
              .fontSize(12)
              .fontColor(this.ink())
              .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .borderRadius(11)
              .border({ width: 1.2, color: this.ink() })
              .margin({ left: 8 })
              .onClick(() => {
                this.writeFrame(FRAME_UNLOCK_V2, '开门0B10');
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .margin({ top: 12 })

          // 自定义 hex
          Row() {
            TextInput({ text: this.hexInput, placeholder: '自定义 hex，如 55AAFF0B0000' })
              .height(40)
              .fontSize(12)
              .fontColor(this.ink())
              .placeholderColor(this.ink3())
              .backgroundColor(this.card())
              .borderRadius(11)
              .border({ width: 1, color: this.line() })
              .layoutWeight(1)
              .onChange((v: string) => {
                this.hexInput = v;
              })
            Text('发送')
              .fontSize(12)
              .fontColor(this.ink())
              .padding({ left: 12, right: 12, top: 10, bottom: 10 })
              .borderRadius(11)
              .border({ width: 1.2, color: this.ink() })
              .margin({ left: 8 })
              .onClick(() => {
                this.sendHexInput();
              })
            Text('存码')
              .fontSize(12)
              .fontColor(this.ink())
              .padding({ left: 12, right: 12, top: 10, bottom: 10 })
              .borderRadius(11)
              .border({ width: 1.2, color: this.ink() })
              .margin({ left: 8 })
              .onClick(() => {
                this.saveCode();
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .margin({ top: 12 })

          // 常用设备
          Row() {
            Text('常用设备')
              .fontSize(10.5)
              .letterSpacing(1)
              .fontColor(this.ink3())
              .layoutWeight(1)
            Text('长按附近设备可固定 ›')
              .fontSize(9.5)
              .fontColor(this.ink3())
          }
          .width('100%')
          .margin({ top: 20, bottom: 9 })

          if (this.favorites.length === 0) {
            Text('还没有常用设备，长按「附近设备」里的某台设备即可固定')
              .fontSize(11)
              .fontColor(this.ink3())
              .width('100%')
              .margin({ bottom: 8 })
          } else {
            Column() {
              ForEach(this.favorites, (fav: FavDevice, idx: number) => {
                Row() {
                  Column() {
                    Text('⭐ ' + fav.name)
                      .fontSize(14.5)
                      .fontColor('#E8663A')
                    Text(fav.mac + (fav.code.length > 0 ? ' · 开门码 ' + fav.code : ''))
                      .fontSize(11)
                      .fontColor(this.ink3())
                      .margin({ top: 3 })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text('开门')
                    .fontSize(12)
                    .fontColor('#FFFFFF')
                    .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                    .backgroundColor('#E8663A')
                    .borderRadius(11)
                    .onClick(() => {
                      this.unlockFavorite(fav);
                    })
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
                .padding({ top: 12, bottom: 12 })
                .gesture(
                  LongPressGesture({ repeat: false })
                    .onAction(() => {
                      this.removeFavorite(fav.mac);
                    })
                )
              }, (fav: FavDevice) => fav.mac + '-' + fav.code)
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
            .backgroundColor(this.card())
            .borderRadius(16)
          }

          // 附近设备
          Row() {
            Text('附近设备')
              .fontSize(10.5)
              .letterSpacing(1)
              .fontColor(this.ink3())
              .layoutWeight(1)
            Text(this.onlyLock ? '只看门锁 · 开' : '只看门锁 · 关')
              .fontSize(10)
              .fontColor(this.onlyLock ? this.accent() : this.ink3())
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(999)
              .border({ width: 1.2, color: this.onlyLock ? this.accent() : this.line() })
              .onClick(() => {
                this.onlyLock = !this.onlyLock;
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .margin({ top: 20, bottom: 9 })

          if (this.visibleDevices().length === 0) {
            Text(this.onlyLock ? '没扫到门锁（关掉「只看门锁」看看）' : '暂无设备')
              .fontSize(12)
              .fontColor(this.ink3())
              .width('100%')
              .padding({ top: 14, bottom: 14, left: 16 })
              .backgroundColor(this.card())
              .borderRadius(16)
          } else {
            Column() {
              ForEach(this.visibleDevices().slice(0, 20), (entry: AdvEntry, idx: number) => {
                Row() {
                  Column() {
                    Text((entry.lockHint ? '⭐ ' : '') + (entry.name.length > 0 ? entry.name : '(未知设备)'))
                      .fontSize(14.5)
                      .fontColor(entry.lockHint ? '#E8663A' : this.ink())
                    Text(entry.deviceId + ' · ' + entry.rssi + 'dBm')
                      .fontSize(11)
                      .fontColor(this.ink3())
                      .margin({ top: 3 })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text(this.isFav(entry.deviceId) ? '开门' : '连接')
                    .fontSize(12)
                    .fontColor(this.isFav(entry.deviceId) ? '#FFFFFF' : this.ink())
                    .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                    .backgroundColor(this.isFav(entry.deviceId) ? '#E8663A' : Color.Transparent)
                    .borderRadius(11)
                    .border({ width: this.isFav(entry.deviceId) ? 0 : 1.4, color: this.ink() })
                    .onClick(() => {
                      const fav = this.favOf(entry.deviceId);
                      if (fav !== null) {
                        this.unlockFavorite(fav);
                      } else {
                        this.connectTo(entry);
                      }
                    })
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
                .padding({ top: 12, bottom: 12 })
                .gesture(
                  LongPressGesture({ repeat: false })
                    .onAction(() => {
                      this.toggleFavorite(entry);
                    })
                )
              }, (entry: AdvEntry) => entry.deviceId + '-' + entry.rssi)
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
            .backgroundColor(this.card())
            .borderRadius(16)
          }

          // 日志
          Text('收发日志')
            .fontSize(10.5)
            .letterSpacing(1)
            .fontColor(this.ink3())
            .width('100%')
            .margin({ top: 20, bottom: 9 })

          Column() {
            ForEach(this.logs.slice(Math.max(0, this.logs.length - 80)), (line: string, idx: number) => {
              Text(line)
                .fontSize(11)
                .fontColor(this.ink2())
                .width('100%')
                .padding({ top: 2, bottom: 2 })
            }, (line: string, idx: number) => idx + '-' + line)
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.card())
          .borderRadius(16)
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 6, bottom: 32 })
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(pal(this.isDark).bg)
  }
}