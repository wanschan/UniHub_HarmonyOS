import { pal } from '../common/Theme';
import { PageHeader } from '../views/PageHeader';
import { back, toast } from '../common/Ui';
import { Prefs } from '../common/Prefs';
import { pasteboard } from '@kit.BasicServicesKit';

const K_LAT: string = 'vloc:lat';
const K_LNG: string = 'vloc:lng';
const K_ALT: string = 'vloc:alt';
const K_ACTIVE: string = 'vloc:active';
const DEFAULT_LAT: number = 38.3135;
const DEFAULT_LNG: number = 117.3300;
const DEFAULT_ALT: number = 6.0;

class PlacePreset {
  name: string;
  lat: number;
  lng: number;

  constructor(name: string, lat: number, lng: number) {
    this.name = name;
    this.lat = lat;
    this.lng = lng;
  }
}

const PRESETS: PlacePreset[] = [
  new PlacePreset('黄骅校区', 38.3135, 117.3300),
  new PlacePreset('沧州学院', 38.3010, 117.3400),
  new PlacePreset('北京天安门', 39.9087, 116.3975),
  new PlacePreset('上海外滩', 31.2397, 121.4900)
];

/** 虚拟定位（对应 Android VirtualLocationActivity） */
@Entry
@Component
struct VirtualLocation {
  @StorageProp('isDark') isDark: boolean = false;
  @State latText: string = '';
  @State lngText: string = '';
  @State altText: string = '';
  @State active: boolean = false;

  aboutToAppear(): void {
    const lat = Prefs.num(K_LAT, DEFAULT_LAT);
    const lng = Prefs.num(K_LNG, DEFAULT_LNG);
    const alt = Prefs.num(K_ALT, DEFAULT_ALT);
    this.latText = lat.toFixed(5);
    this.lngText = lng.toFixed(5);
    this.altText = alt.toFixed(1);
    this.active = Prefs.bool(K_ACTIVE, false);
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

  private savePrefs(): void {
    const la = parseFloat(this.latText);
    const lo = parseFloat(this.lngText);
    const al = parseFloat(this.altText);
    if (!Number.isNaN(la)) {
      Prefs.putNum(K_LAT, la);
    }
    if (!Number.isNaN(lo)) {
      Prefs.putNum(K_LNG, lo);
    }
    if (!Number.isNaN(al)) {
      Prefs.putNum(K_ALT, al);
    }
    Prefs.putBool(K_ACTIVE, this.active);
  }

  private applyLocation(): void {
    const la = parseFloat(this.latText.trim());
    const lo = parseFloat(this.lngText.trim());
    const alRaw = this.altText.trim();
    const al = alRaw.length === 0 ? 0 : parseFloat(alRaw);
    if (Number.isNaN(la) || Number.isNaN(lo)) {
      toast('请填写有效的经纬度');
      return;
    }
    if (la < -90 || la > 90 || lo < -180 || lo > 180) {
      toast('经纬度超出范围');
      return;
    }
    if (Number.isNaN(al)) {
      toast('海拔格式不对');
      return;
    }
    this.active = true;
    this.savePrefs();
    toast('已保存坐标 ' + la.toFixed(5) + ', ' + lo.toFixed(5));
  }

  private stopMock(): void {
    this.active = false;
    this.savePrefs();
    toast('已停止模拟定位记录');
  }

  private pickPreset(p: PlacePreset): void {
    this.latText = p.lat.toFixed(5);
    this.lngText = p.lng.toFixed(5);
    toast('已填入「' + p.name + '」坐标');
    this.applyLocation();
  }

  private async copyCoords(): Promise<void> {
    const la = parseFloat(this.latText.trim());
    const lo = parseFloat(this.lngText.trim());
    if (Number.isNaN(la) || Number.isNaN(lo)) {
      toast('请填写有效的经纬度');
      return;
    }
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, la.toFixed(6) + ',' + lo.toFixed(6));
      await pasteboard.getSystemPasteboard().setData(data);
      toast('坐标已复制，可粘贴到系统位置模拟工具');
    } catch (e) {
      const err = e as Error;
      toast('复制失败：' + err.message);
    }
  }

  @Builder
  fieldRow(label: string, placeholder: string, value: string, which: number) {
    Row() {
      Text(label)
        .fontSize(14)
        .fontColor(this.ink2())
        .width(56)
      TextInput({ text: value, placeholder: placeholder })
        .type(InputType.NUMBER_DECIMAL)
        .fontSize(15)
        .fontColor(this.ink())
        .placeholderColor(this.ink3())
        .backgroundColor(Color.Transparent)
        .padding(0)
        .layoutWeight(1)
        .onChange((v: string) => {
          if (which === 0) {
            this.latText = v;
          } else if (which === 1) {
            this.lngText = v;
          } else {
            this.altText = v;
          }
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 6, bottom: 6 })
  }

  build() {
    Column() {
      PageHeader({ title: '虚拟定位', subtitle: this.active ? '坐标已记录 · 可复制到系统位置模拟' : '模拟位置 · 本地保存' })
      Scroll() {
        Column() {
          // 状态卡
          Column() {
            Text('MOCK STATUS')
              .fontSize(10)
              .letterSpacing(2)
              .fontColor('#99FFFFFF')
            Text(this.active ? this.latText + ', ' + this.lngText : '未开启')
              .fontSize(26)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.active ? '#4CD07D' : '#99FFFFFF')
              .margin({ top: 8 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(20)
          .backgroundColor('#15171C')
          .borderRadius(20)
          .margin({ top: 14 })

          Text('坐标')
            .fontSize(10.5)
            .letterSpacing(1)
            .fontColor(this.ink3())
            .width('100%')
            .margin({ top: 20, bottom: 9 })

          // 坐标卡
          Column() {
            this.fieldRow('纬度', '-90 ~ 90', this.latText, 0)
            Divider().color(pal(this.isDark).hairline).strokeWidth(1)
            this.fieldRow('经度', '-180 ~ 180', this.lngText, 1)
            Divider().color(pal(this.isDark).hairline).strokeWidth(1)
            this.fieldRow('海拔', '可留空', this.altText, 2)

            Row() {
              Text('应用此位置')
                .fontSize(14)
                .fontColor(this.isDark ? '#0D0F13' : '#FFFFFF')
                .textAlign(TextAlign.Center)
                .height(44)
                .layoutWeight(1)
                .backgroundColor(this.accent())
                .borderRadius(12)
                .onClick(() => {
                  this.applyLocation();
                })
              if (this.active) {
                Blank().width(10)
                Text('停止模拟')
                  .fontSize(14)
                  .fontColor(this.ink())
                  .textAlign(TextAlign.Center)
                  .height(44)
                  .layoutWeight(1)
                  .borderRadius(12)
                  .border({ width: 1.5, color: this.line() })
                  .onClick(() => {
                    this.stopMock();
                  })
              }
            }
            .width('100%')
            .margin({ top: 16 })

            Text('复制坐标')
              .fontSize(13)
              .fontColor(this.accent())
              .textAlign(TextAlign.Center)
              .height(40)
              .width('100%')
              .margin({ top: 10 })
              .onClick(() => {
                this.copyCoords();
              })
          }
          .width('100%')
          .padding(18)
          .backgroundColor(this.card())
          .borderRadius(18)

          Text('常用位置')
            .fontSize(10.5)
            .letterSpacing(1)
            .fontColor(this.ink3())
            .width('100%')
            .margin({ top: 18, bottom: 9 })

          // 常用位置
          Column() {
            ForEach(PRESETS, (p: PlacePreset, idx: number) => {
              Column() {
                if (idx > 0) {
                  Divider().color(pal(this.isDark).hairline).strokeWidth(1)
                }
                Row() {
                  Column() {
                    Text(p.name)
                      .fontSize(14.5)
                      .fontColor(this.ink())
                    Text(p.lat.toFixed(5) + ', ' + p.lng.toFixed(5))
                      .fontSize(10.5)
                      .fontColor(this.ink3())
                      .margin({ top: 3 })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text('设为当前位置')
                    .fontSize(11.5)
                    .fontColor(this.isDark ? '#0D0F13' : '#FFFFFF')
                    .padding({ left: 12, right: 12, top: 7, bottom: 7 })
                    .backgroundColor(this.ink())
                    .borderRadius(9)
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
                .padding({ top: 13, bottom: 13 })
                .onClick(() => {
                  this.pickPreset(p);
                })
              }
              .width('100%')
            }, (p: PlacePreset) => p.name)
          }
          .width('100%')
          .padding({ left: 16, right: 16 })
          .backgroundColor(this.card())
          .borderRadius(16)

          // 说明卡
          Column() {
            Text('首次使用前设置一次')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.ink())
            Text('1. 打开系统「开发者选项 → 位置模拟」（或使用调试命令）\n' +
              '2. 把 UniHub 设为模拟位置应用（或选择本应用调试）\n' +
              '3. 回到这里填入坐标，点「应用此位置」\n' +
              '4. 点「复制坐标」粘贴到系统位置模拟工具\n\n' +
              '说明：HarmonyOS 未向第三方应用开放 Android 那种 addTestProvider 接口，' +
              '本页负责保存与复制坐标，实际注入需要系统开发者选项配合。')
              .fontSize(12.5)
              .fontColor(this.ink3())
              .lineHeight(20)
              .width('100%')
              .margin({ top: 10 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 18, right: 18, top: 16, bottom: 16 })
          .backgroundColor(this.card())
          .borderRadius(16)
          .margin({ top: 14 })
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