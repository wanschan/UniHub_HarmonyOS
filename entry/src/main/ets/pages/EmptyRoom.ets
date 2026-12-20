import { pal } from '../common/Theme';
import { PageHeader } from '../views/PageHeader';
import { back } from '../common/Ui';

class Room {
  name: string;
  capacity: number;
  free: boolean;

  constructor(name: string, capacity: number, free: boolean) {
    this.name = name;
    this.capacity = capacity;
    this.free = free;
  }
}

const BUILDING_LABELS: string[] = ['A 座', 'B 座', 'C 座', '图书馆'];
const BUILDING_CODES: string[] = ['A', 'B', 'C', 'L'];
const SLOTS: string[] = ['1–2 节', '3–4 节', '5–6 节', '7–8 节'];
const PREFIXES: number[] = [101, 102, 103, 104, 201, 202, 203, 301, 302, 401, 402, 503];
const CAPACITIES: number[] = [40, 60, 80, 120];

/** 空闲教室（对应 Android EmptyRoomActivity） */
@Entry
@Component
struct EmptyRoom {
  @StorageProp('isDark') isDark: boolean = false;
  @State building: number = 0;
  @State slot: number = 0;

  private ink(): string {
    return pal(this.isDark).ink;
  }

  private ink2(): string {
    return pal(this.isDark).ink2;
  }

  private ink3(): string {
    return pal(this.isDark).ink3;
  }

  private ink4(): string {
    return pal(this.isDark).ink4;
  }

  private rooms(): Room[] {
    const prefix = PREFIXES[this.building];
    const list: Room[] = [];
    for (let i = 0; i < 12; i++) {
      const no = prefix + i;
      const seed = (no * 31 + this.slot * 17 + this.building * 7) % 10;
      const free = seed < 6;
      const capacity = CAPACITIES[(no + i) % 4];
      list.push(new Room(BUILDING_CODES[this.building] + '-' + no, capacity, free));
    }
    list.sort((a: Room, b: Room) => {
      if (a.free !== b.free) {
        return a.free ? -1 : 1;
      }
      if (a.name !== b.name) {
        return a.name < b.name ? -1 : 1;
      }
      return 0;
    });
    return list;
  }

  private freeCount(): number {
    let n = 0;
    const data = this.rooms();
    for (let i = 0; i < data.length; i++) {
      if (data[i].free) {
        n++;
      }
    }
    return n;
  }

  build() {
    Column() {
      PageHeader({ title: '空闲教室', subtitle: '教务处排课快照 · 每 5 分钟刷新' })
      Scroll() {
        Column() {
          // 概览卡
          Column() {
            Text('NOW FREE')
              .fontSize(10)
              .letterSpacing(2)
              .fontColor('#99FFFFFF')
            Text(this.freeCount() + ' 间空闲')
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
              .margin({ top: 4 })
            Text(BUILDING_LABELS[this.building] + ' · ' + SLOTS[this.slot] + ' · 共 ' + this.rooms().length + ' 间')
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

          Text('教学楼')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.ink2())
            .width('100%')
            .margin({ top: 20, bottom: 8 })
          Row() {
            ForEach(BUILDING_LABELS, (label: string, idx: number) => {
              Text(label)
                .fontSize(13)
                .fontWeight(idx === this.building ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(idx === this.building ? pal(this.isDark).onInk : this.ink2())
                .textAlign(TextAlign.Center)
                .height(38)
                .layoutWeight(1)
                .backgroundColor(idx === this.building ? this.ink() : pal(this.isDark).segTrack)
                .borderRadius(11)
                .margin({ left: idx > 0 ? 8 : 0 })
                .onClick(() => {
                  this.building = idx;
                })
            }, (label: string, idx: number) => label + idx)
          }
          .width('100%')

          Text('节次')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.ink2())
            .width('100%')
            .margin({ top: 16, bottom: 8 })
          Row() {
            ForEach(SLOTS, (label: string, idx: number) => {
              Text(label)
                .fontSize(13)
                .fontColor(idx === this.slot ? this.ink() : this.ink3())
                .fontWeight(idx === this.slot ? FontWeight.Bold : FontWeight.Normal)
                .textAlign(TextAlign.Center)
                .height(38)
                .layoutWeight(1)
                .backgroundColor(pal(this.isDark).card)
                .borderRadius(11)
                .border({
                  width: 1.3,
                  color: idx === this.slot ? this.ink() : pal(this.isDark).line
                })
                .margin({ left: idx > 0 ? 8 : 0 })
                .onClick(() => {
                  this.slot = idx;
                })
            }, (label: string, idx: number) => label + idx)
          }
          .width('100%')

          Text('教室')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.ink2())
            .width('100%')
            .margin({ top: 20, bottom: 8 })

          Column() {
            ForEach(this.rooms(), (room: Room, idx: number) => {
              Column() {
                if (idx > 0) {
                  Divider()
                    .color(pal(this.isDark).hairline)
                    .strokeWidth(1)
                }
                Row() {
                  Column() {
                    Text(room.name)
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.ink())
                    Text('可容纳 ' + room.capacity + ' 人')
                      .fontSize(10.5)
                      .fontColor(this.ink3())
                      .margin({ top: 4 })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text(room.free ? '空闲' : '上课中')
                    .fontSize(11)
                    .fontColor(room.free ? '#2F7D4F' : this.ink4())
                    .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                    .backgroundColor(room.free ? '#DCECDF' : pal(this.isDark).card2)
                    .borderRadius(999)
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
                .padding({ top: 12, bottom: 12 })
              }
              .width('100%')
            }, (room: Room, idx: number) => this.building + '-' + this.slot + '-' + room.name)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 4, bottom: 4 })
          .backgroundColor(pal(this.isDark).card)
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