import { pal, TINT_BG, TINT_FG } from '../common/Theme';
import { PageHeader } from '../views/PageHeader';
import { back, go, toast } from '../common/Ui';

class Material {
  title: string;
  course: string;
  type: string;
  size: string;
  downloads: number;

  constructor(title: string, course: string, type: string, size: string, downloads: number) {
    this.title = title;
    this.course = course;
    this.type = type;
    this.size = size;
    this.downloads = downloads;
  }
}

const CATEGORIES: string[] = ['全部', '计组', '网安', 'Web', '英语', '高数'];

const MATERIALS: Material[] = [
  new Material('计算机组成原理 期末复习提纲（2026 秋）', '计组', 'PDF', '3.2 MB', 1284),
  new Material('计组 实验四：单周期 CPU 验收要点', '计组', 'PDF', '860 KB', 642),
  new Material('计组 历年真题 2019–2025 合集', '计组', 'ZIP', '18.6 MB', 2210),
  new Material('网络安全 渗透测试实验指导书', '网安', 'PDF', '5.4 MB', 908),
  new Material('网安 期中复习 · 密码学部分思维导图', '网安', 'PNG', '1.1 MB', 377),
  new Material('Web 程序设计 课程设计模板（含登录示例）', 'Web', 'ZIP', '2.7 MB', 1520),
  new Material('Web 前端常用组件速查表', 'Web', 'PDF', '740 KB', 486),
  new Material('综合英语 IV 单元词汇与作文模板', '英语', 'DOCX', '1.9 MB', 1024),
  new Material('四六级高频词 1200（带例句）', '英语', 'PDF', '2.2 MB', 3105),
  new Material('概率论与数理统计 公式手册', '高数', 'PDF', '1.4 MB', 1663),
  new Material('线性代数 期末冲刺 30 题', '高数', 'PDF', '980 KB', 780)
];

function badgeTint(type: string): number {
  if (type === 'ZIP') {
    return 0;
  }
  if (type === 'PNG') {
    return 4;
  }
  if (type === 'DOCX') {
    return 1;
  }
  return 3;
}

/** 学习资料（对应 Android MaterialsActivity） */
@Entry
@Component
struct Materials {
  @StorageProp('isDark') isDark: boolean = false;
  @State category: string = '全部';

  private ink(): string {
    return pal(this.isDark).ink;
  }

  private ink2(): string {
    return pal(this.isDark).ink2;
  }

  private ink3(): string {
    return pal(this.isDark).ink3;
  }

  private data(): Material[] {
    if (this.category === '全部') {
      return MATERIALS;
    }
    const out: Material[] = [];
    for (let i = 0; i < MATERIALS.length; i++) {
      if (MATERIALS[i].course === this.category) {
        out.push(MATERIALS[i]);
      }
    }
    return out;
  }

  build() {
    Column() {
      PageHeader({ title: '学习资料', subtitle: '计算机科学与技术 · 同学共享' })
      Scroll() {
        Column() {
          Scroll() {
            Row() {
              ForEach(CATEGORIES, (label: string) => {
                Text(label)
                  .fontSize(13)
                  .fontWeight(this.category === label ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.category === label ? pal(this.isDark).onInk : this.ink2())
                  .padding({ left: 15, right: 15, top: 8, bottom: 8 })
                  .backgroundColor(this.category === label ? this.ink() : pal(this.isDark).segTrack)
                  .borderRadius(999)
                  .margin({ right: 8 })
                  .onClick(() => {
                    this.category = label;
                  })
              }, (label: string) => label)
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')
          .margin({ top: 14 })

          Text('共 ' + this.data().length + ' 份资料 · 按热度排序')
            .fontSize(10.5)
            .fontColor(this.ink3())
            .width('100%')
            .margin({ top: 14, bottom: 10 })

          ForEach(this.data(), (item: Material) => {
            Row() {
              Text(item.type)
                .fontSize(11)
                .fontWeight(FontWeight.Bold)
                .fontColor(TINT_FG[badgeTint(item.type)])
                .textAlign(TextAlign.Center)
                .width(44)
                .height(44)
                .borderRadius(12)
                .backgroundColor(TINT_BG[badgeTint(item.type)])
              Column() {
                Text(item.title)
                  .fontSize(14)
                  .fontColor(this.ink())
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .lineHeight(20)
                Text(item.course + ' · ' + item.type + ' · ' + item.size + ' · ' + item.downloads + ' 次下载')
                  .fontSize(10)
                  .fontColor(this.ink3())
                  .margin({ top: 6 })
              }
              .alignItems(HorizontalAlign.Start)
              .margin({ left: 12 })
              .layoutWeight(1)
            }
            .width('100%')
            .padding(14)
            .alignItems(VerticalAlign.Center)
            .backgroundColor(pal(this.isDark).card)
            .borderRadius(16)
            .margin({ bottom: 10 })
            .onClick(() => {
              toast(item.title + ' · ' + item.size + '，已加入下载队列');
            })
          }, (item: Material) => item.title)

          // 页脚
          Row() {
            Column() {
              Text('上传 / 找更多资料')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.ink())
              Text('在浏览器里打开校园网盘或课程站点')
                .fontSize(11)
                .fontColor(this.ink3())
                .margin({ top: 4 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text('打开浏览器 →')
              .fontSize(12)
              .fontColor(pal(this.isDark).accent)
              .onClick(() => {
                go('pages/Browser');
              })
          }
          .width('100%')
          .padding(14)
          .backgroundColor(pal(this.isDark).card)
          .borderRadius(16)
          .margin({ top: 8, bottom: 30 })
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