import { router } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { CLICK_WORK_TAB_JS, COURSE_LIST_EXTRACT_JS, EXTRACT_JS, GRADE_EXTRACT_JS, HOMEWORK_EXTRACT_JS } from '../data/BrowserScripts';
import { TimetableStore } from '../data/TimetableStore';
import { TimetableParser, TtReport } from '../data/TimetableParser';
import { GradeParser, GradeReport } from '../data/GradeParser';
import { GradeStore } from '../data/GradeStore';
import { HomeworkParser } from '../data/HomeworkParser';
import { HomeworkStore } from '../data/HomeworkStore';
import { pal } from '../common/Theme';
import { back, toast } from '../common/Ui';

const HOME_URL: string = 'resource://rawfile/browser_home.html';

/** 内置浏览器（对应 Android BrowserActivity 的核心链路：打开教务 / 学习通并注入脚本导入） */
@Entry
@Component
struct Browser {
  @StorageProp('isDark') isDark: boolean = false;
  @State pageUrl: string = HOME_URL;
  @State inputUrl: string = '';
  @State currentUrl: string = '';
  @State loading: boolean = false;
  @State busy: boolean = false;
  @State hint: string = '';
  @State pageTitle: string = 'Embedded browser';
  @State pageSubtitle: string = '登录教务系统 → 打开课表页 → 点导入';
  private controller: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    try {
      const p = router.getParams() as Record<string, Object>;
      if (p !== undefined && p !== null) {
        const t = p['title'];
        if (typeof t === 'string' && (t as string).trim().length > 0) {
          this.pageTitle = (t as string).trim();
        }
        const st = p['subtitle'];
        if (typeof st === 'string' && (st as string).trim().length > 0) {
          this.pageSubtitle = (st as string).trim();
        }
        const u = p['url'];
        if (typeof u === 'string' && (u as string).length > 0) {
          this.pageUrl = u as string;
          this.inputUrl = u as string;
          this.currentUrl = u as string;
          return;
        }
      }
    } catch (err) {
    }
    this.inputUrl = '';
  }

  private bg(): string {
    return pal(this.isDark).bg;
  }

  private ink(): string {
    return pal(this.isDark).ink;
  }

  private ink3(): string {
    return pal(this.isDark).ink3;
  }

  private accent(): string {
    return pal(this.isDark).accent;
  }

  private loadUrl(u: string): void {
    try {
      this.controller.loadUrl(u);
    } catch (err) {
      const e = err as Error;
      toast('打开失败：' + (e.message.length > 0 ? e.message : '无法加载地址'));
    }
  }

  private goUrl(raw: string): void {
    let u = raw.trim();
    if (u.length === 0) {
      return;
    }
    if (u.indexOf('://') < 0 && !u.startsWith('resource:')) {
      u = 'https://' + u;
    }
    this.pageUrl = u;
    this.inputUrl = u;
    this.currentUrl = u;
    this.hint = '';
    this.loadUrl(u);
  }

  private goHome(): void {
    this.pageUrl = HOME_URL;
    this.inputUrl = '';
    this.currentUrl = HOME_URL;
    this.hint = '';
    this.loadUrl(HOME_URL);
  }

  private canGoBack(): boolean {
    try {
      return this.controller.accessBackward();
    } catch (err) {
      return false;
    }
  }

  private backPage(): void {
    if (this.canGoBack()) {
      try {
        this.controller.backward();
        return;
      } catch (err) {
      }
    }
    back();
  }

  private refresh(): void {
    try {
      this.controller.refresh();
    } catch (err) {
      this.pageUrl = this.pageUrl;
    }
  }

  // ------------------------------------------------------------ 脚本导入

  private async importTimetable(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.hint = '正在识别课表…';
    try {
      const raw = await this.controller.runJavaScript(EXTRACT_JS);
      const report: TtReport = TimetableParser.inspect(raw);
      if (report.courses > 0) {
        const courses = TimetableParser.parse(raw);
        TimetableStore.save(courses, 'browser:' + this.currentUrl);
        toast('已导入 ' + courses.length + ' 门课');
        this.hint = '已导入 ' + courses.length + ' 门课';
      } else {
        toast('没识别到课程');
        this.hint = report.detail.length > 400 ? report.detail.substring(0, 400) : report.detail;
      }
    } catch (err) {
      const e = err as Error;
      toast('识别失败：' + e.message);
      this.hint = '识别失败：' + e.message;
    }
    this.busy = false;
  }

  private async importGrades(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.hint = '正在识别成绩…';
    try {
      const raw = await this.controller.runJavaScript(GRADE_EXTRACT_JS);
      const report: GradeReport = GradeParser.inspect(raw);
      if (report.items.length > 0) {
        GradeStore.save(report.items, 'browser:' + this.currentUrl);
        toast('已导入 ' + report.items.length + ' 条成绩');
        this.hint = '已导入 ' + report.items.length + ' 条成绩';
      } else {
        toast('没识别到成绩行');
        this.hint = report.detail.length > 400 ? report.detail.substring(0, 400) : report.detail;
      }
    } catch (err) {
      const e = err as Error;
      toast('识别失败：' + e.message);
      this.hint = '识别失败：' + e.message;
    }
    this.busy = false;
  }

  private async importHomework(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.hint = '正在识别作业…';
    try {
      let raw = await this.controller.runJavaScript(HOMEWORK_EXTRACT_JS);
      let report = HomeworkParser.inspect(raw);
      if (report.items.length === 0 && report.hasWorkTab) {
        // 课程外壳页：先点「作业」导航再抓一次
        await this.controller.runJavaScript(CLICK_WORK_TAB_JS);
        raw = await this.controller.runJavaScript(HOMEWORK_EXTRACT_JS);
        report = HomeworkParser.inspect(raw);
      }
      if (report.items.length > 0) {
        const merged = HomeworkStore.merge(report.items, 'browser:' + this.currentUrl);
        toast('已导入 ' + report.items.length + ' 条作业（共 ' + merged.length + ' 条）');
        this.hint = '已导入 ' + report.items.length + ' 条作业';
      } else {
        toast('没识别到作业');
        this.hint = report.detail.length > 400 ? report.detail.substring(0, 400) : report.detail;
      }
    } catch (err) {
      const e = err as Error;
      toast('识别失败：' + e.message);
      this.hint = '识别失败：' + e.message;
    }
    this.busy = false;
  }

  private async extractCourses(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    try {
      const raw = await this.controller.runJavaScript(COURSE_LIST_EXTRACT_JS);
      this.hint = raw.length > 600 ? raw.substring(0, 600) : raw;
      toast('已提取课程列表信息');
    } catch (err) {
      const e = err as Error;
      toast('提取失败：' + e.message);
    }
    this.busy = false;
  }

  @Builder
  actionChip(label: string, key: string) {
    Text(label)
      .fontSize(12)
      .fontColor(this.ink())
      .padding({ left: 12, right: 12, top: 7, bottom: 7 })
      .backgroundColor(pal(this.isDark).card)
      .borderRadius(10)
      .margin({ right: 8 })
      .onClick(() => {
        if (key === 'tt') {
          this.importTimetable();
        } else if (key === 'grade') {
          this.importGrades();
        } else if (key === 'hw') {
          this.importHomework();
        } else if (key === 'course') {
          this.extractCourses();
        } else if (key === 'home') {
          this.goHome();
        }
      })
  }

  build() {
    Column() {
      // 顶部：返回圆钮 + 标题/副标题 + 刷新圆钮（对应 Android BrowserActivity.buildTopBar）
      Row() {
        Text('←')
          .fontSize(17)
          .fontColor(this.ink())
          .textAlign(TextAlign.Center)
          .width(38)
          .height(38)
          .borderRadius(19)
          .border({ width: 1.5, color: pal(this.isDark).line })
          .onClick(() => {
            this.backPage();
          })
        Column() {
          Text(this.pageTitle)
            .fontSize(19)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.ink())
          Text(this.pageSubtitle)
            .fontSize(11)
            .fontColor(this.ink3())
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 12 })
        .layoutWeight(1)
        Text('↻')
          .fontSize(16)
          .fontColor(this.ink())
          .textAlign(TextAlign.Center)
          .width(38)
          .height(38)
          .borderRadius(19)
          .border({ width: 1.5, color: pal(this.isDark).line })
          .onClick(() => {
            this.refresh();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 10 })
      .alignItems(VerticalAlign.Center)

      // 地址栏
      Row() {
        TextInput({ text: this.inputUrl, placeholder: '输入网址，例如 https://jw.example.edu.cn' })
          .height(38)
          .fontSize(13)
          .fontColor(this.ink())
          .placeholderColor(pal(this.isDark).ink4)
          .backgroundColor(pal(this.isDark).card)
          .borderRadius(12)
          .padding({ left: 12, right: 12 })
          .layoutWeight(1)
          .onChange((v: string) => {
            this.inputUrl = v;
          })
          .onSubmit(() => {
            this.goUrl(this.inputUrl);
          })
        Text('前往')
          .fontSize(13)
          .fontColor(pal(this.isDark).onInk)
          .textAlign(TextAlign.Center)
          .padding({ left: 16, right: 16, top: 9, bottom: 9 })
          .backgroundColor(this.ink())
          .borderRadius(12)
          .margin({ left: 8 })
          .onClick(() => {
            this.goUrl(this.inputUrl);
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
      .alignItems(VerticalAlign.Center)

      // 脚本导入动作条
      Scroll() {
        Row() {
          this.actionChip('首页', 'home')
          this.actionChip('导入课表', 'tt')
          this.actionChip('导入成绩', 'grade')
          this.actionChip('导入作业', 'hw')
          this.actionChip('提取课程', 'course')
        }
        .padding({ left: 14, right: 14 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
      .height(44)

      if (this.hint.length > 0) {
        Text(this.hint)
          .fontSize(10.5)
          .fontColor(this.ink3())
          .maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .padding({ left: 14, right: 14, bottom: 6 })
      }

      if (this.loading) {
        Row()
          .width('100%')
          .height(2)
          .backgroundColor(this.accent())
      }

      Web({ src: this.pageUrl, controller: this.controller })
        .width('100%')
        .layoutWeight(1)
        .javaScriptAccess(true)
        .domStorageAccess(true)
        .fileAccess(true)
        .mixedMode(MixedMode.All)
        .onPageBegin((event) => {
          this.loading = true;
          if (event !== undefined) {
            this.currentUrl = event.url;
            this.inputUrl = event.url;
          }
        })
        .onPageEnd((event) => {
          this.loading = false;
          if (event !== undefined) {
            this.currentUrl = event.url;
            this.inputUrl = event.url;
          }
        })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.bg())
  }
}
