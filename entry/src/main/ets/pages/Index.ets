import { StartPrefs } from '../common/StartPrefs';
import { pal, ThemePrefs } from '../common/Theme';
import { go } from '../common/Ui';
import { openItem } from '../common/Routes';
import { HomeView } from '../views/HomeView';
import { TimetableView } from '../views/TimetableView';
import { CirclesView } from '../views/CirclesView';
import { MeView } from '../views/MeView';
import { HomeOverviewView } from '../views/HomeOverviewView';

const TAB_LABELS: string[] = ['首页', '课表', '圈子', '我'];

/** 主壳（对应 Android MainActivity）：底纹 + 四个 Tab 页面 + 悬浮玻璃药丸导航 + 首页总览层 */
@Entry
@Component
struct Index {
  @StorageProp('isDark') isDark: boolean = false;
  @State tab: number = 0;
  @State tick: number = 0;
  @State overviewShown: boolean = false;
  @State barW: number = 0;

  aboutToAppear(): void {
    ThemePrefs.apply();
    this.applyStartTarget();
  }

  onPageShow(): void {
    this.tick = this.tick + 1;
  }

  /** 返回键：先收总览层 → 回首页 → 交给系统 */
  onBackPress(): boolean {
    if (this.overviewShown) {
      this.overviewShown = false;
      return true;
    }
    if (this.tab !== 0) {
      this.tab = 0;
      this.tick = this.tick + 1;
      return true;
    }
    return false;
  }

  private applyStartTarget(): void {
    const target = StartPrefs.resolve();
    if (target === StartPrefs.TAB_TIMETABLE) {
      this.tab = 1;
      return;
    }
    if (target === StartPrefs.TAB_CIRCLES) {
      this.tab = 2;
      return;
    }
    if (target === StartPrefs.TAB_ME) {
      this.tab = 3;
      return;
    }
    if (target === StartPrefs.TAB_HOME) {
      // 启动落在首页：直接显示总览层（与 Android 一致，首帧就是总览）
      this.tab = 0;
      this.overviewShown = true;
      return;
    }
    this.tab = 0;
    let page = '';
    if (target === StartPrefs.PAGE_GRADES) {
      page = 'pages/Grades';
    } else if (target === StartPrefs.PAGE_CALENDAR) {
      page = 'pages/Calendar';
    } else if (target === StartPrefs.PAGE_ROOMS) {
      page = 'pages/EmptyRoom';
    } else if (target === StartPrefs.PAGE_MATERIALS) {
      page = 'pages/Materials';
    } else if (target === StartPrefs.PAGE_BROWSER) {
      page = 'pages/Browser';
    }
    if (page.length > 0) {
      setTimeout(() => {
        go(page);
      }, 300);
    }
  }

  /**
   * 点 Tab：
   *  - 点别的 Tab：切过去并收起总览层
   *  - 从别的 Tab 点「首页」：回到首页并落总览层
   *  - 已在首页再点「首页」：总览层开 / 关
   */
  private selectTab(index: number): void {
    if (index !== 0) {
      this.overviewShown = false;
      this.tab = index;
      this.tick = this.tick + 1;
      return;
    }
    if (this.tab !== 0) {
      this.tab = 0;
      this.overviewShown = true;
      this.tick = this.tick + 1;
      return;
    }
    this.overviewShown = !this.overviewShown;
    if (this.overviewShown) {
      this.tick = this.tick + 1;
    }
  }

  private tabBg(): string {
    return this.isDark ? '#CC0D0F13' : '#CCF5F7FA';
  }

  private tabRing(): string {
    return this.isDark ? '#2EFFFFFF' : '#F2FFFFFF';
  }

  /** 悬浮玻璃药丸导航（对应 Android TabBar）：高 56、圆角 22、底边距 14、左右 14 */
  @Builder
  tabBar() {
    Row() {
      Stack() {
        // 选中指示药丸：固定在第 0 格内缩 6，随 tab 平移
        if (this.barW > 0) {
          Column()
            .width(this.barW / 4 - 12)
            .height(44)
            .borderRadius(16)
            .backgroundColor(pal(this.isDark).ink)
            .position({ x: 6, y: 6 })
            .translate({ x: (this.barW / 4) * this.tab })
            .animation({ duration: 420, curve: Curve.FastOutSlowIn })
        }
        Row() {
          ForEach(TAB_LABELS, (label: string, index: number) => {
            Text(label)
              .fontSize(16)
              .fontWeight(this.tab === index ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.tab === index ? pal(this.isDark).onInk : pal(this.isDark).tabFg)
              .textAlign(TextAlign.Center)
              .layoutWeight(1)
              .height('100%')
              .onClick(() => {
                this.selectTab(index);
              })
          }, (label: string, index: number) => label + '-' + index)
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height(56)
      .borderRadius(22)
      .backgroundColor(this.tabBg())
      .border({ width: 1.2, color: this.tabRing() })
      .onAreaChange((oldValue: Area, newValue: Area) => {
        const w = Number(newValue.width);
        if (!Number.isNaN(w) && w !== this.barW) {
          this.barW = w;
        }
      })
    }
    .width('100%')
    .padding({ left: 14, right: 14, bottom: 14 })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      // 页面内容铺满全屏（含导航条后方），导航条悬浮压在内容上。
      // 总览层显示时底层不再渲染首页，避免 Today / 工具启动条 / 插件列表与总览重叠。
      if (!this.overviewShown) {
        Stack() {
          if (this.tab === 0) {
            HomeView({
              tick: this.tick,
              onOpenItem: (id: string): void => {
                openItem(id);
              }
            })
          } else if (this.tab === 1) {
            TimetableView({ tick: this.tick })
          } else if (this.tab === 2) {
            CirclesView({ tick: this.tick })
          } else {
            MeView({ tick: this.tick })
          }
        }
        .width('100%')
        .height('100%')
      }

      // 首页总览层：压在四个 Tab 之上、导航条之下
      if (this.overviewShown) {
        HomeOverviewView({
          tick: this.tick,
          onOpenItem: (id: string): void => {
            openItem(id);
          },
          onOpenMore: (): void => {
            this.overviewShown = false;
          }
        })
      }

      // 悬浮导航条
      this.tabBar()
    }
    .width('100%')
    .height('100%')
    .linearGradient({
      angle: 160,
      colors: [
        [this.isDark ? '#171A21' : '#F8F9FB', 0],
        [this.isDark ? '#12151B' : '#EFF1F5', 0.55],
        [this.isDark ? '#090B0F' : '#E2E5EB', 1]
      ]
    })
  }
}
