import { router } from '@kit.ArkUI';
import { common, Want } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { AuthStore } from '../auth/AuthStore';
import { Config } from '../common/Config';
import { StartPrefs, StartTarget } from '../common/StartPrefs';
import { ThemePrefs, pal } from '../common/Theme';
import { confirmDialog, go, toast } from '../common/Ui';
import { AppCtx } from '../common/AppCtx';
import { HomeGroup, HomeGroups } from '../data/HomeGroups';
import { ProfileApi } from '../data/ProfileApi';
import { AvatarEditor } from '../data/AvatarEditor';
import { AvatarView } from './AvatarView';
import { photoAccessHelper } from '@kit.MediaLibraryKit';

const SHEET_NONE: number = 0;
const SHEET_SETTINGS: number = 1;
const SHEET_GROUPS: number = 2;
const SHEET_FAQ: number = 3;
const SHEET_ABOUT: number = 4;
const SHEET_PRIVACY: number = 5;
const SHEET_CONTACT: number = 6;
const SHEET_VIP: number = 7;

class OptionItem {
  value: string;
  label: string;

  constructor(value: string, label: string) {
    this.value = value;
    this.label = label;
  }
}

class FaqItem {
  q: string;
  a: string;

  constructor(q: string, a: string) {
    this.q = q;
    this.a = a;
  }
}

class PrivacyItem {
  name: string;
  val: string;
  use: string;

  constructor(name: string, val: string, use: string) {
    this.name = name;
    this.val = val;
    this.use = use;
  }
}

class ContactItem {
  k: string;
  v: string;

  constructor(k: string, v: string) {
    this.k = k;
    this.v = v;
  }
}

const LANGS: OptionItem[] = [
  new OptionItem('auto', '跟随系统'),
  new OptionItem('zh', '中文'),
  new OptionItem('en', 'English')
];

const THEMES: OptionItem[] = [
  new OptionItem('light', '亮色'),
  new OptionItem('dark', '暗色'),
  new OptionItem('auto', '跟随系统')
];

const START_MODES: OptionItem[] = [
  new OptionItem('timetable', '课表'),
  new OptionItem('tools', '工具'),
  new OptionItem('custom', '自定义')
];

const FAQS: FaqItem[] = [
  new FaqItem('怎么把教务系统的课表导入？',
    '课表页右上角点「导入课表」，会打开 App 内置的浏览器：登录教务系统、进入「我的课表」页，再点底部的「导入当前页课表」即可，数据只存在本机。想清空课表时，长按「导入课表」按钮即可。'),
  new FaqItem('换手机之后数据还在吗？',
    '课表、订阅与圈子账号跟着校园账号走，登录同一账号即可恢复；本地偏好（主题、语言）需要重新设置。')
];

const PRIVACY_ITEMS: PrivacyItem[] = [
  new PrivacyItem('账号信息', '手机号 · 学号', '用于登录、找回账号，以及与教务系统绑定课表。'),
  new PrivacyItem('位置信息', '仅使用期间', '用于推荐最近的食堂、饮水点与共享单车，不保存历史轨迹。'),
  new PrivacyItem('交易记录', '近 6 个月', '展示校园卡与订阅流水；仅在您主动查询时读取。'),
  new PrivacyItem('设备信息', '型号 · 系统版本', '排查兼容性与崩溃问题，不含广告标识符。'),
  new PrivacyItem('相机', '按需授权', '仅用于「扫码前往」，不录制、不上传画面。')
];

const CONTACT_ITEMS: ContactItem[] = [
  new ContactItem('邮箱', 'wanschan@outlook.com'),
  new ContactItem('', '项目工作室'),
  new ContactItem('邮箱', '1951247801@qq.com'),
  new ContactItem('', '开发者'),
  new ContactItem('邮箱', '2211320443@qq.com'),
  new ContactItem('', '开发者'),
  new ContactItem('工作室', '第一实验楼 C508 西')
];

/** 「我」页（对应 Android MePage）：页头个人信息 + 功能菜单（可展开更多）+ 会员卡 + 底部弹层 */
@Component
export struct MeView {
  @StorageProp('isDark') isDark: boolean = false;
  @Prop @Watch('onTickChange') tick: number = 0;
  @State name: string = '';
  @State email: string = '';
  @State avatarUrl: string = '';
  @State avatarMenu: boolean = false;
  @State busyAvatar: boolean = false;
  @State moreOpen: boolean = false;
  @State sheet: number = SHEET_NONE;
  @State showNameEdit: boolean = false;
  @State nameInput: string = '';
  @State themeVal: string = 'light';
  @State langVal: string = 'auto';
  @State startMode: string = 'tools';
  @State startTarget: string = 'tab:0';
  @State groupList: HomeGroup[] = [];
  @State addingGroup: boolean = false;
  @State newGroupName: string = '';
  @State newGroupPicked: string[] = [];
  @State groupCatalog: string[] = [];
  @State faqOpen: boolean[] = [false, false];
  @State updLabel: string = '检测更新';
  @State updHint: string = '';

  aboutToAppear(): void {
    this.reload();
  }

  onTickChange(): void {
    this.reload();
  }

  private reload(): void {
    this.name = AuthStore.displayName();
    this.email = AuthStore.email();
    this.avatarUrl = AuthStore.avatarUrl();
    this.themeVal = ThemePrefs.theme();
    this.langVal = ThemePrefs.lang();
    this.startMode = StartPrefs.mode();
    this.startTarget = StartPrefs.target();
    this.groupList = HomeGroups.groups();
    this.updHint = '当前 ' + Config.VERSION_NAME + ' · 2026.06';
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

  private ink4(): string {
    return pal(this.isDark).ink4;
  }

  private accent(): string {
    return pal(this.isDark).accent;
  }

  private menuIcon(light: Resource, dark: Resource): Resource {
    return this.isDark ? dark : light;
  }

  // ------------------------------------------------------------ 顶部头

  @Builder
  head() {
    Row() {
      Stack() {
        AvatarView({
          ownerId: this.email,
          name: this.name,
          url: this.avatarUrl,
          avatarSize: 54,
          textSize: 23
        })
      }
      .onClick(() => {
        if (this.email.trim().length === 0) {
          toast('请先登录后再设置头像');
          return;
        }
        this.avatarMenu = true;
      })

      Column() {
        Text('Hello,')
          .fontFamily('monospace')
          .fontSize(13)
          .letterSpacing(1.3)
          .fontColor(this.ink2())
        Text(this.name.length > 0 ? this.name : '同学')
          .fontSize(23)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.ink())
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 3 })
        Text(this.email)
          .fontFamily('monospace')
          .fontSize(10.5)
          .fontColor(this.ink3())
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 15 })
      .layoutWeight(1)
      .onClick(() => {
        this.openRename();
      })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 6, bottom: 4 })
  }

  // ------------------------------------------------------------ 菜单行

  @Builder
  menuRow(icon: Resource, label: string, more: boolean) {
    Row() {
      Image(icon)
        .width(20)
        .height(20)
      Text(label)
        .fontSize(15.5)
        .fontColor(this.ink())
        .margin({ left: 11 })
        .layoutWeight(1)
      Text('›')
        .fontSize(17)
        .fontColor(this.ink4())
        .rotate({ angle: more && this.moreOpen ? 90 : 0 })
        .animation({ duration: 260 })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 16, bottom: 16 })
    .onClick(() => {
      if (more) {
        this.moreOpen = !this.moreOpen;
        return;
      }
      if (label === '全局设置') {
        this.sheet = SHEET_SETTINGS;
      } else if (label === '编辑组') {
        this.groupList = HomeGroups.groups();
        this.addingGroup = false;
        this.sheet = SHEET_GROUPS;
      } else if (label === '常见问题') {
        this.sheet = SHEET_FAQ;
      }
    })
  }

  @Builder
  rowDivider() {
    Divider()
      .strokeWidth(1)
      .color(pal(this.isDark).hairline2)
  }

  @Builder
  subDivider() {
    Divider()
      .strokeWidth(1)
      .color(pal(this.isDark).hairline)
  }

  @Builder
  subRow(label: string, external: boolean) {
    Row() {
      Text(label)
        .fontSize(14.5)
        .fontColor(this.ink2())
        .layoutWeight(1)
      Text(external ? '↗' : '›')
        .fontSize(external ? 15 : 17)
        .fontColor(this.ink4())
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 31, top: 13, bottom: 13 })
    .onClick(() => {
      if (label === '关于 UniHub') {
        this.sheet = SHEET_ABOUT;
      } else if (label === '个人信息收集清单') {
        this.sheet = SHEET_PRIVACY;
      } else if (label === '联系我们') {
        this.sheet = SHEET_CONTACT;
      } else if (label === 'GitHub 直连') {
        this.openExternal('https://github.com');
      }
    })
  }

  @Builder
  logoutRow() {
    Row() {
      Image($r('app.media.ic_logout'))
        .width(20)
        .height(20)
      Text('退出登录')
        .fontSize(15.5)
        .fontColor(this.accent())
        .margin({ left: 11 })
        .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 16, bottom: 16 })
    .onClick(() => {
      this.confirmLogout();
    })
  }

  // ------------------------------------------------------------ 会员卡

  @Builder
  vipCard() {
    Stack() {
      Image($r('app.media.vip_contour'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)
        .borderRadius(22)

      Column() {
        Text('立即订阅 49CNY')
          .fontSize(27)
          .fontWeight(FontWeight.Bold)
          .fontColor('#F4F5F7')
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)

      Column() {
        Row() {
          Text('订阅服务')
            .fontSize(12.5)
            .fontColor('#E8E9EC')
            .lineHeight(18)
            .layoutWeight(1)
          Text('详细信息›')
            .fontSize(12.5)
            .fontColor('#C9CCD2')
            .onClick(() => {
              this.sheet = SHEET_VIP;
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Bottom)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.End)
      .padding({ left: 20, right: 20, bottom: 18 })
    }
    .width('100%')
    .height(158)
    .borderRadius(22)
    .margin({ top: 34 })
  }

  // ------------------------------------------------------------ 操作

  private openRename(): void {
    this.nameInput = this.name;
    this.showNameEdit = true;
  }

  private saveName(): void {
    const v = this.nameInput.trim();
    AuthStore.setName(v);
    this.name = AuthStore.displayName();
    this.showNameEdit = false;
    // 昵称同步到服务端，别人打开我的主页看到的是新名字
    const ownerId = this.email.trim().length > 0 ? this.email.trim() : 'anonymous';
    ProfileApi.save(ownerId, AuthStore.displayName(), AuthStore.avatarUrl()).catch(() => {
    });
  }

  private async pickAvatar(): Promise<void> {
    if (this.busyAvatar) {
      return;
    }
    this.avatarMenu = false;
    try {
      const opts = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      opts.maxSelectNumber = 1;
      const picker = new photoAccessHelper.PhotoViewPicker();
      const result = await picker.select(opts);
      const picked = result.photoUris;
      if (picked.length === 0) {
        return;
      }
      this.busyAvatar = true;
      toast('正在上传头像…');
      const ownerId = this.email.trim().length > 0 ? this.email.trim() : 'anonymous';
      const b64 = await AvatarEditor.encode(picked[0]);
      const url = await AvatarEditor.uploadAndSave(b64, ownerId, AuthStore.displayName());
      this.avatarUrl = url;
      toast('头像已更新');
    } catch (e) {
      const err = e as Error;
      toast('上传失败：' + (err.message.length > 0 ? err.message : '未知错误'));
    }
    this.busyAvatar = false;
  }

  private async clearAvatar(): Promise<void> {
    if (this.busyAvatar) {
      return;
    }
    this.avatarMenu = false;
    this.busyAvatar = true;
    try {
      const ownerId = this.email.trim().length > 0 ? this.email.trim() : 'anonymous';
      await AvatarEditor.clear(ownerId, AuthStore.displayName());
      this.avatarUrl = '';
      toast('已恢复默认头像');
    } catch (e) {
      const err = e as Error;
      toast('恢复失败：' + (err.message.length > 0 ? err.message : '未知错误'));
    }
    this.busyAvatar = false;
  }

  private async confirmLogout(): Promise<void> {
    const ok = await confirmDialog('退出登录', '退出后需要重新用邮箱验证码登录，本机已有的课表与设置不会删除。');
    if (!ok) {
      return;
    }
    AuthStore.signOut();
    router.replaceUrl({ url: 'pages/Login' }).catch(() => {
    });
  }

  private openExternal(url: string): void {
    const ctx = AppCtx.get();
    if (ctx === null) {
      toast('没找到可用的浏览器');
      return;
    }
    const want: Want = { action: 'ohos.want.action.viewData', uri: url };
    ctx.startAbility(want).catch(() => {
      toast('没找到可用的浏览器');
    });
  }

  private pickTheme(value: string): void {
    ThemePrefs.setTheme(value);
    this.themeVal = ThemePrefs.theme();
    toast(value === 'light' ? '主题：亮色' : (value === 'dark' ? '主题：暗色' : '主题：跟随系统'));
  }

  private pickLang(value: string): void {
    ThemePrefs.setLang(value);
    this.langVal = ThemePrefs.lang();
    toast(value === 'auto' ? '语言：跟随系统' : (value === 'zh' ? '语言：中文' : 'Language: English'));
  }

  private pickStartMode(value: string): void {
    StartPrefs.setMode(value);
    this.startMode = StartPrefs.mode();
    toast(value === 'timetable' ? '启动页面：课表（下次打开生效）' :
      (value === 'custom' ? '启动页面：自定义（下次打开生效）' : '启动页面：工具（下次打开生效）'));
  }

  private pickStartTarget(target: string): void {
    StartPrefs.setTarget(target);
    this.startTarget = StartPrefs.target();
    toast('启动页面：' + StartPrefs.targetText(target) + '（下次打开生效）');
  }

  private customTargets(): StartTarget[] {
    return StartPrefs.customTargets();
  }

  private checkUpdate(): void {
    if (this.updLabel === '检测中…') {
      return;
    }
    this.updLabel = '检测中…';
    this.updHint = '正在检查更新…';
    setTimeout(() => {
      this.updLabel = '已是最新';
      this.updHint = '当前 ' + Config.VERSION_NAME + ' · 已是最新版本';
      toast('已是最新版本');
    }, 900);
  }

  // ------------------------------------------------------------ 弹层小件

  @Builder
  sheetHandle() {
    Column()
      .width(40)
      .height(4)
      .borderRadius(4)
      .backgroundColor(this.ink4())
      .margin({ bottom: 16 })
  }

  @Builder
  sheetTitle(text: string) {
    Text(text)
      .fontSize(19)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.ink())
      .width('100%')
  }

  @Builder
  sheetSub(text: string, top: number, bottom: number) {
    Text(text)
      .fontSize(13)
      .fontColor(this.ink3())
      .lineHeight(20.8)
      .width('100%')
      .padding({ top: top, bottom: bottom })
  }

  @Builder
  sectionLabel(text: string, top: number) {
    Text(text)
      .fontFamily('monospace')
      .fontSize(10.5)
      .letterSpacing(1.2)
      .fontColor(this.ink3())
      .width('100%')
      .padding({ top: top, bottom: 9 })
  }

  @Builder
  segPill(label: string, on: boolean, size: number, onClick: () => void) {
    Text(label)
      .fontSize(size)
      .fontWeight(on ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(on ? pal(this.isDark).onInk : this.ink2())
      .textAlign(TextAlign.Center)
      .padding({ top: 9, bottom: 9 })
      .borderRadius(10)
      .backgroundColor(on ? this.ink() : '#00000000')
      .layoutWeight(1)
      .onClick(() => {
        onClick();
      })
  }

  @Builder
  cta(label: string, onClick: () => void) {
    Text(label)
      .fontSize(15)
      .fontColor(pal(this.isDark).onInk)
      .textAlign(TextAlign.Center)
      .width('100%')
      .padding({ top: 14, bottom: 14 })
      .backgroundColor(this.ink())
      .borderRadius(14)
      .onClick(() => {
        onClick();
      })
  }

  // ------------------------------------------------------------ 设置弹层

  @Builder
  settingsSheet() {
    this.sheetTitle('全局设置')

    this.sectionLabel('语言', 14)
    Row() {
      ForEach(LANGS, (opt: OptionItem) => {
        Column() {
          this.segPill(opt.label, this.langVal === opt.value, 13.5, () => {
            this.pickLang(opt.value);
          })
        }
        .layoutWeight(1)
      }, (opt: OptionItem) => 'lang-' + opt.value)
    }
    .width('100%')
    .padding(4)
    .backgroundColor(pal(this.isDark).segTrack)
    .borderRadius(13)

    this.sectionLabel('主题', 20)
    Row() {
      ForEach(THEMES, (opt: OptionItem) => {
        Column() {
          this.segPill(opt.label, this.themeVal === opt.value, 13.5, () => {
            this.pickTheme(opt.value);
          })
        }
        .layoutWeight(1)
      }, (opt: OptionItem) => 'theme-' + opt.value)
    }
    .width('100%')
    .padding(4)
    .backgroundColor(pal(this.isDark).segTrack)
    .borderRadius(13)

    this.sectionLabel('启动页面', 20)
    Row() {
      ForEach(START_MODES, (opt: OptionItem) => {
        Column() {
          this.segPill(opt.label, this.startMode === opt.value, 13.5, () => {
            this.pickStartMode(opt.value);
          })
        }
        .layoutWeight(1)
      }, (opt: OptionItem) => 'start-' + opt.value)
    }
    .width('100%')
    .padding(4)
    .backgroundColor(pal(this.isDark).segTrack)
    .borderRadius(13)

    if (this.startMode === StartPrefs.MODE_CUSTOM) {
      Column() {
        ForEach(this.targetRows(), (row: StartTarget[], rIdx: number) => {
          Row() {
            ForEach(row, (t: StartTarget, cIdx: number) => {
              Column() {
                this.segPill(t.label, this.startTarget === t.value, 12.5, () => {
                  this.pickStartTarget(t.value);
                })
              }
              .layoutWeight(1)
              .margin({ left: cIdx > 0 ? 8 : 0 })
            }, (t: StartTarget, cIdx: number) => t.value + '-' + cIdx)
          }
          .width('100%')
          .margin({ top: rIdx > 0 ? 8 : 0 })
          .alignItems(VerticalAlign.Top)
        }, (row: StartTarget[], rIdx: number) => 'targetRow' + rIdx)
      }
      .width('100%')
      .padding({ top: 10 })
    }

    Divider()
      .strokeWidth(1)
      .color(pal(this.isDark).line)
      .margin({ top: 20 })

    Row() {
      Column() {
        Text('版本更新')
          .fontSize(15)
          .fontColor(this.ink())
        Text(this.updHint)
          .fontFamily('monospace')
          .fontSize(11.5)
          .fontColor(this.ink3())
          .margin({ top: 5 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text(this.updLabel)
        .fontSize(13)
        .fontColor(this.ink())
        .padding({ left: 15, right: 15, top: 8, bottom: 8 })
        .borderRadius(999)
        .border({ width: 1.4, color: this.ink() })
        .onClick(() => {
          this.checkUpdate();
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 18 })
  }

  private targetRows(): StartTarget[][] {
    const all = StartPrefs.customTargets();
    const rows: StartTarget[][] = [];
    for (let i = 0; i < all.length; i += 4) {
      const row: StartTarget[] = [];
      for (let j = i; j < i + 4 && j < all.length; j++) {
        row.push(all[j]);
      }
      rows.push(row);
    }
    return rows;
  }

  // ------------------------------------------------------------ 编辑组弹层

  @Builder
  groupsSheet() {
    this.sheetTitle('编辑组')
    this.sheetSub('组是首页的分区，可增删；「常用」固定在最前', 5, 16)

    if (this.groupList.length === 0) {
      Text('还没有自定义组，点下方「新增组」创建一个')
        .fontSize(13)
        .fontColor(this.ink3())
        .width('100%')
        .padding({ top: 8, bottom: 8 })
    } else {
      ForEach(this.groupList, (g: HomeGroup, idx: number) => {
        Column() {
          if (idx > 0) {
            Divider()
              .strokeWidth(1)
              .color(pal(this.isDark).line)
          }
          Row() {
            Column() {
              Text(g.title)
                .fontSize(15.5)
                .fontColor(this.ink())
              Text(this.groupItemsText(g))
                .fontFamily('monospace')
                .fontSize(10.5)
                .fontColor(this.ink3())
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .margin({ top: 4 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text('删除')
              .fontSize(13)
              .fontColor(this.accent())
              .padding({ left: 14, top: 6, bottom: 6 })
              .onClick(() => {
                HomeGroups.setHidden(g.id, true);
                this.groupList = HomeGroups.groups();
                toast('已删除「' + g.title + '」');
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .padding({ top: 14, bottom: 14 })
        }
        .width('100%')
      }, (g: HomeGroup) => g.id + '-' + g.title + '-' + g.items.join('|'))
    }

    if (this.addingGroup) {
      Column() {
        TextInput({ text: this.newGroupName, placeholder: '组名，例如「校园服务」' })
          .width('100%')
          .height(44)
          .fontSize(16)
          .fontColor(this.ink())
          .placeholderColor(this.ink3())
          .backgroundColor(pal(this.isDark).card)
          .borderRadius(12)
          .padding({ left: 12, right: 12 })
          .maxLength(12)
          .onChange((v: string) => {
            this.newGroupName = v;
          })

        Text('选择「' + (this.newGroupName.trim().length > 0 ? this.newGroupName.trim() : '新组') + '」里的功能')
          .fontSize(13)
          .fontColor(this.ink3())
          .width('100%')
          .margin({ top: 12, bottom: 6 })

        ForEach(this.groupCatalog, (id: string) => {
          Row() {
            Text(HomeGroups.title(id))
              .fontSize(15)
              .fontColor(this.ink())
              .layoutWeight(1)
            if (this.newGroupPicked.indexOf(id) >= 0) {
              Text('✓')
                .fontSize(15)
                .fontColor(this.accent())
            }
          }
          .width('100%')
          .height(44)
          .onClick(() => {
            this.toggleNewGroupPick(id);
          })
        }, (id: string) => 'cat-' + id)

        Row() {
          Text('取消')
            .fontSize(14)
            .fontColor(this.ink2())
            .textAlign(TextAlign.Center)
            .padding({ top: 12, bottom: 12 })
            .layoutWeight(1)
            .onClick(() => {
              this.addingGroup = false;
            })
          Text('创建')
            .fontSize(15)
            .fontColor(pal(this.isDark).onInk)
            .textAlign(TextAlign.Center)
            .padding({ top: 12, bottom: 12 })
            .layoutWeight(1)
            .backgroundColor(this.ink())
            .borderRadius(14)
            .margin({ left: 10 })
            .onClick(() => {
              this.createGroup();
            })
        }
        .width('100%')
        .margin({ top: 12 })
      }
      .width('100%')
      .margin({ top: 8 })
    } else {
      Column() {
        this.cta('＋ 新增组', () => {
          this.groupCatalog = HomeGroups.selectableCatalog();
          this.newGroupName = '';
          this.newGroupPicked = [];
          this.addingGroup = true;
        })
      }
      .width('100%')
      .margin({ top: 20 })
    }
  }

  private groupItemsText(g: HomeGroup): string {
    const parts: string[] = [];
    for (let i = 0; i < g.items.length; i++) {
      parts.push(HomeGroups.title(g.items[i]));
    }
    return parts.join(' · ');
  }

  private toggleNewGroupPick(id: string): void {
    const next: string[] = [];
    let found = false;
    for (let i = 0; i < this.newGroupPicked.length; i++) {
      if (this.newGroupPicked[i] === id) {
        found = true;
      } else {
        next.push(this.newGroupPicked[i]);
      }
    }
    if (!found) {
      next.push(id);
    }
    this.newGroupPicked = next;
  }

  private createGroup(): void {
    const name = this.newGroupName.trim();
    if (name.length === 0) {
      toast('组名不能为空');
      return;
    }
    const id = 'g' + Date.now();
    const groups = HomeGroups.groups();
    groups.push(new HomeGroup(id, name, this.newGroupPicked.slice()));
    HomeGroups.saveGroups(groups);
    this.groupList = HomeGroups.groups();
    this.addingGroup = false;
    toast('已创建组「' + name + '」');
  }

  // ------------------------------------------------------------ 常见问题弹层

  private toggleFaq(idx: number): void {
    const next = this.faqOpen.slice();
    next[idx] = !next[idx];
    this.faqOpen = next;
  }

  @Builder
  faqSheet() {
    this.sheetTitle('常见问题')
    this.sheetSub('点开查看详情，仍有疑问可在「更多 · 联系我们」找到我们', 5, 16)
    Divider()
      .strokeWidth(1)
      .color(pal(this.isDark).line)

    ForEach(FAQS, (item: FaqItem, idx: number) => {
      Column() {
        Row() {
          Text(item.q)
            .fontSize(14.5)
            .fontColor(this.ink())
            .lineHeight(21.75)
            .layoutWeight(1)
          Text(this.faqOpen[idx] ? '−' : '＋')
            .fontSize(17)
            .fontColor(this.ink4())
            .margin({ left: 12 })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ top: 15, bottom: 15 })
        .onClick(() => {
          this.toggleFaq(idx);
        })

        if (this.faqOpen[idx]) {
          Text(item.a)
            .fontSize(13.5)
            .fontColor(this.ink3())
            .lineHeight(21.87)
            .width('100%')
            .padding({ left: 0, bottom: 15 })
        }

        Divider()
          .strokeWidth(1)
          .color(pal(this.isDark).line)
      }
      .width('100%')
    }, (item: FaqItem, idx: number) => 'faq' + idx)
  }

  // ------------------------------------------------------------ 关于弹层

  @Builder
  aboutRow(doc: string) {
    Column() {
      Row() {
        Text(doc)
          .fontSize(14)
          .fontColor(this.ink())
          .layoutWeight(1)
        Text('›')
          .fontSize(16)
          .fontColor(this.ink4())
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ top: 13, bottom: 13 })
      .onClick(() => {
        toast(doc + '（Demo 占位）');
      })

      Divider()
        .strokeWidth(1)
        .color(pal(this.isDark).line)
    }
    .width('100%')
  }

  @Builder
  aboutSheet() {
    this.sheetTitle('关于 UniHub')

    Row() {
      Image($r('app.media.logo_mark'))
        .width(56)
        .height(56)
        .borderRadius(17)
        .backgroundColor('#FFFFFF')
        .border({ width: 1, color: pal(this.isDark).line })
        .objectFit(ImageFit.Contain)

      Column() {
        Text('UniHub')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.ink())
        Text('VERSION ' + Config.VERSION_NAME + ' · BUILD 2026.06')
          .fontFamily('monospace')
          .fontSize(11)
          .letterSpacing(0.66)
          .fontColor(this.ink3())
          .margin({ top: 5 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 14 })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 20 })

    Text('把课程表、门禁、饮水、洗衣、打印这些校园里的小事收进一个 App —— 少装几个小程序，少走几趟路。')
      .fontSize(13.5)
      .fontColor(this.ink3())
      .lineHeight(22.68)
      .width('100%')
      .padding({ top: 16 })

    Column() {
      this.aboutRow('服务条款')
      this.aboutRow('隐私政策')
      this.aboutRow('开源许可')
    }
    .width('100%')
    .padding({ top: 18 })
  }

  // ------------------------------------------------------------ 隐私弹层

  @Builder
  privacySheet() {
    this.sheetTitle('个人信息收集清单')
    this.sheetSub('我们只收集提供服务所必需的信息，你可以随时撤回授权', 5, 16)

    ForEach(PRIVACY_ITEMS, (item: PrivacyItem, idx: number) => {
      Column() {
        if (idx > 0) {
          Divider()
            .strokeWidth(1)
            .color(pal(this.isDark).line)
        }
        Column() {
          Row() {
            Text(item.name)
              .fontSize(14.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.ink())
              .layoutWeight(1)
            Text(item.val)
              .fontFamily('monospace')
              .fontSize(10.5)
              .fontColor(this.ink3())
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Text(item.use)
            .fontSize(13)
            .fontColor(this.ink3())
            .lineHeight(20.15)
            .width('100%')
            .padding({ top: 5 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ top: 13, bottom: 13 })
      }
      .width('100%')
    }, (item: PrivacyItem, idx: number) => 'privacy' + idx)
  }

  // ------------------------------------------------------------ 联系弹层

  @Builder
  contactSheet() {
    this.sheetTitle('联系我们')
    this.sheetSub('复制邮箱即可，看到消息会尽快回复', 5, 16)
    Divider()
      .strokeWidth(1)
      .color(pal(this.isDark).line)

    ForEach(CONTACT_ITEMS, (item: ContactItem, idx: number) => {
      Column() {
        if (idx > 0) {
          Divider()
            .strokeWidth(1)
            .color(pal(this.isDark).line)
        }
        Row() {
          Text(item.k)
            .fontSize(14.5)
            .fontColor(this.ink())
            .layoutWeight(1)
          Text(item.v)
            .fontFamily('monospace')
            .fontSize(12)
            .fontColor(this.ink3())
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ top: 14, bottom: 14 })
      }
      .width('100%')
    }, (item: ContactItem, idx: number) => 'contact' + idx)

    Column() {
      this.cta('复制邮箱', () => {
        this.copyEmail();
      })
    }
    .width('100%')
    .margin({ top: 22 })
  }

  private copyEmail(): void {
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, 'wanschan@outlook.com');
      pasteboard.getSystemPasteboard().setDataSync(data);
      toast('邮箱已复制');
    } catch (e) {
      toast('复制失败');
    }
  }

  // ------------------------------------------------------------ 订阅弹层

  @Builder
  vipSheet() {
    this.sheetTitle('订阅服务')
    this.sheetSub('仅作工具使用，暂不收取费用', 5, 16)
    Column() {
      this.cta('知道了', () => {
        this.sheet = SHEET_NONE;
      })
    }
    .width('100%')
    .margin({ top: 22 })
  }

  @Builder
  sheetBody() {
    if (this.sheet === SHEET_SETTINGS) {
      this.settingsSheet()
    } else if (this.sheet === SHEET_GROUPS) {
      this.groupsSheet()
    } else if (this.sheet === SHEET_FAQ) {
      this.faqSheet()
    } else if (this.sheet === SHEET_ABOUT) {
      this.aboutSheet()
    } else if (this.sheet === SHEET_PRIVACY) {
      this.privacySheet()
    } else if (this.sheet === SHEET_CONTACT) {
      this.contactSheet()
    } else if (this.sheet === SHEET_VIP) {
      this.vipSheet()
    }
  }

  @Builder
  bottomSheet() {
    Column() {
      Column() {
        Scroll() {
          Column() {
            this.sheetHandle()
            this.sheetBody()
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 20, right: 20, top: 10, bottom: 28 })
        }
        .width('100%')
        .constraintSize({ maxHeight: 620 })
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .width('100%')
      .backgroundColor(pal(this.isDark).bg)
      .borderRadius({ topLeft: 26, topRight: 26 })
      .clip(true)
      .onClick(() => {
      })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.End)
    .backgroundColor('#66000000')
    .onClick(() => {
      this.sheet = SHEET_NONE;
    })
  }

  // ------------------------------------------------------------ 头像菜单

  @Builder
  avatarSheet() {
    Column() {
      Column() {
        this.sheetHandle()
        this.sheetTitle('设置头像')
        this.sheetSub('从相册选一张图片，自动压缩后上传；换设备用同一邮箱登录会自动同步', 5, 16)

        Row() {
          Text('从相册选择')
            .fontSize(15.5)
            .fontColor(this.ink())
            .layoutWeight(1)
          Text('›')
            .fontSize(17)
            .fontColor(this.ink4())
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ top: 15, bottom: 15 })
        .onClick(() => {
          this.pickAvatar();
        })

        Divider()
          .strokeWidth(1)
          .color(pal(this.isDark).line)

        Row() {
          Text('恢复默认头像')
            .fontSize(15.5)
            .fontColor(this.accent())
            .layoutWeight(1)
          if (this.avatarUrl.length > 0) {
            Text('当前使用自定义头像')
              .fontSize(11)
              .fontColor(this.ink3())
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ top: 15, bottom: 15 })
        .onClick(() => {
          this.clearAvatar();
        })

        Text('取消')
          .fontSize(14.5)
          .fontColor(this.ink2())
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .backgroundColor(pal(this.isDark).card)
          .borderRadius(14)
          .margin({ top: 16 })
          .onClick(() => {
            this.avatarMenu = false;
          })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, top: 10, bottom: 28 })
    }
    .width('100%')
    .backgroundColor(pal(this.isDark).bg)
    .borderRadius({ topLeft: 26, topRight: 26 })
    .clip(true)
    .onClick(() => {
    })
  }

  @Builder
  avatarMenuOverlay() {
    Column() {
      this.avatarSheet()
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.End)
    .backgroundColor('#66000000')
    .onClick(() => {
      this.avatarMenu = false;
    })
  }

  @Builder
  nameDialog() {
    Column() {
      Column() {
        Text('修改用户名')
          .fontSize(19)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.ink())
          .width('100%')
        Text('最多 16 个字，随时可以再改。')
          .fontSize(13)
          .fontColor(this.ink3())
          .width('100%')
          .margin({ top: 6, bottom: 14 })
        TextInput({ text: this.nameInput, placeholder: '留空则用邮箱前缀' })
          .width('100%')
          .height(44)
          .fontSize(15)
          .fontColor(this.ink())
          .placeholderColor(this.ink3())
          .backgroundColor(pal(this.isDark).card)
          .borderRadius(12)
          .padding({ left: 12, right: 12 })
          .maxLength(16)
          .onChange((v: string) => {
            this.nameInput = v;
          })
        Row() {
          Text('取消')
            .fontSize(14)
            .fontColor(this.ink2())
            .textAlign(TextAlign.Center)
            .height(42)
            .layoutWeight(1)
            .backgroundColor(pal(this.isDark).card)
            .borderRadius(12)
            .onClick(() => {
              this.showNameEdit = false;
            })
          Text('保存')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(pal(this.isDark).onInk)
            .textAlign(TextAlign.Center)
            .height(42)
            .layoutWeight(1)
            .backgroundColor(this.ink())
            .borderRadius(12)
            .margin({ left: 10 })
            .onClick(() => {
              this.saveName();
            })
        }
        .width('100%')
        .margin({ top: 16 })
      }
      .width('86%')
      .padding(20)
      .borderRadius(20)
      .backgroundColor(pal(this.isDark).bg)
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
      })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#80000000')
    .onClick(() => {
      this.showNameEdit = false;
    })
  }

  build() {
    Stack() {
      Column() {
        // 固定页头
        Column() {
          this.head()
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 56 })

        Scroll() {
          Column() {
            // 功能菜单
            Column() {
              this.menuRow(
                this.menuIcon($r('app.media.ic_settings_ink2'), $r('app.media.ic_settings_ink2d')),
                '全局设置', false)
              this.rowDivider()
              this.menuRow(
                this.menuIcon($r('app.media.ic_edit_group_ink2'), $r('app.media.ic_edit_group_ink2d')),
                '编辑组', false)
              this.rowDivider()
              this.menuRow(
                this.menuIcon($r('app.media.ic_faq_ink2'), $r('app.media.ic_faq_ink2d')),
                '常见问题', false)
              this.rowDivider()
              this.menuRow(
                this.menuIcon($r('app.media.ic_more_dots_ink2'), $r('app.media.ic_more_dots_ink2d')),
                '更多', true)
              this.rowDivider()

              if (this.moreOpen) {
                Column() {
                  this.subRow('关于 UniHub', false)
                  this.subDivider()
                  this.subRow('个人信息收集清单', false)
                  this.subDivider()
                  this.subRow('联系我们', false)
                  this.subDivider()
                  this.subRow('GitHub 直连', true)
                  this.subDivider()
                }
                .width('100%')
              }

              this.logoutRow()
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
            .borderRadius(22)
            .backgroundColor(pal(this.isDark).card)

            // 会员卡
            this.vipCard()
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 20, right: 20, top: 24, bottom: 108 })
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .width('100%')
      .height('100%')

      if (this.sheet !== SHEET_NONE) {
        this.bottomSheet()
      }

      if (this.avatarMenu) {
        this.avatarMenuOverlay()
      }

      if (this.showNameEdit) {
        this.nameDialog()
      }
    }
    .width('100%')
    .height('100%')
  }
}
