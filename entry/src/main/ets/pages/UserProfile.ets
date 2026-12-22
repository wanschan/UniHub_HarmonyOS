import { router } from '@kit.ArkUI';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { pal, TINT_BG, TINT_FG } from '../common/Theme';
import { back, goWith, toast } from '../common/Ui';
import { AuthStore } from '../auth/AuthStore';
import { CirclesApi, RemotePost } from '../data/CirclesApi';
import { LibraryStore } from '../data/LibraryStore';
import { PlaceStore, PlacedContent } from '../data/PlaceStore';
import { ProfileApi } from '../data/ProfileApi';
import { AvatarEditor } from '../data/AvatarEditor';
import { AvatarView } from '../views/AvatarView';
import { PageHeader } from '../views/PageHeader';

function circleBg(name: string): string {
  if (name === '二手书市') {
    return TINT_BG[2];
  }
  if (name === '美食探店') {
    return TINT_BG[3];
  }
  if (name === '电竞开黑') {
    return TINT_BG[4];
  }
  return TINT_BG[0];
}

function circleFg(name: string): string {
  if (name === '二手书市') {
    return TINT_FG[2];
  }
  if (name === '美食探店') {
    return TINT_FG[3];
  }
  if (name === '电竞开黑') {
    return TINT_FG[4];
  }
  return TINT_FG[0];
}

function friendlyTime(iso: string): string {
  if (iso.length === 0) {
    return '';
  }
  const t = new Date(iso).getTime();
  if (Number.isNaN(t)) {
    return '';
  }
  const diff = Date.now() - t;
  if (diff < 60000) {
    return '刚刚';
  }
  if (diff < 3600000) {
    return Math.floor(diff / 60000) + ' 分钟前';
  }
  if (diff < 86400000) {
    return Math.floor(diff / 3600000) + ' 小时前';
  }
  const d = new Date(t);
  return (d.getMonth() + 1) + '月' + d.getDate() + '日';
}

/**
 * 发帖人主页（对应 Android UserProfileActivity）：
 * 头像 + 用户名 + TA 发表的全部动态。从圈子流 / 动态详情的作者行进入；本人可从这里换头像。
 */
@Entry
@Component
struct UserProfile {
  @StorageProp('isDark') isDark: boolean = false;
  @State ownerId: string = '';
  @State name: string = '同学';
  @State avatarUrl: string = '';
  @State posts: RemotePost[] = [];
  @State loading: boolean = true;
  @State err: string = '';
  @State avatarMenu: boolean = false;
  @State busyAvatar: boolean = false;

  aboutToAppear(): void {
    try {
      const p = router.getParams() as Record<string, Object>;
      if (p !== undefined && p !== null) {
        if (p['ownerId'] !== undefined) {
          this.ownerId = p['ownerId'] as string;
        }
        if (p['authorName'] !== undefined) {
          const n = p['authorName'] as string;
          if (n.trim().length > 0) {
            this.name = n;
          }
        }
        if (p['avatarUrl'] !== undefined) {
          this.avatarUrl = p['avatarUrl'] as string;
        }
      }
    } catch (e) {
    }
    this.loadProfile();
  }

  onPageShow(): void {
    this.loadPosts();
  }

  private isMe(): boolean {
    const me = AuthStore.email().trim().length > 0 ? AuthStore.email().trim() : 'anonymous';
    return this.ownerId === me;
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

  private card(): string {
    return pal(this.isDark).card;
  }

  private async loadProfile(): Promise<void> {
    try {
      const pf = await ProfileApi.get(this.ownerId);
      if (pf !== null) {
        if (pf.displayName.length > 0) {
          this.name = pf.displayName;
        }
        this.avatarUrl = pf.avatarUrl;
      }
    } catch (e) {
    }
  }

  private async loadPosts(): Promise<void> {
    this.loading = true;
    this.err = '';
    try {
      this.posts = await CirclesApi.listPostsByOwner(this.ownerId);
    } catch (e) {
      const er = e as Error;
      this.err = er.message;
    }
    this.loading = false;
  }

  private subtitleText(): string {
    return this.isMe() ? '我的圈子动态' : 'TA 的圈子动态';
  }

  private countText(): string {
    if (this.loading) {
      return '正在加载动态…';
    }
    if (this.err.length > 0 && this.posts.length === 0) {
      return '动态加载失败';
    }
    return '共 ' + this.posts.length + ' 条动态';
  }

  private bodyOf(p: RemotePost): string {
    const linked = LibraryStore.splitLink(p.content);
    const placed = PlaceStore.splitPlace(linked.body);
    return placed.body;
  }

  private placeOf(p: RemotePost): string {
    const linked = LibraryStore.splitLink(p.content);
    return PlaceStore.splitPlace(linked.body).place;
  }

  private async pickAvatar(): Promise<void> {
    if (this.busyAvatar) {
      return;
    }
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
      const b64 = await AvatarEditor.encode(picked[0]);
      const url = await AvatarEditor.uploadAndSave(b64, this.ownerId, this.name);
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
    this.busyAvatar = true;
    try {
      await AvatarEditor.clear(this.ownerId, this.name);
      this.avatarUrl = '';
      toast('已恢复默认头像');
    } catch (e) {
      const err = e as Error;
      toast('恢复失败：' + (err.message.length > 0 ? err.message : '未知错误'));
    }
    this.busyAvatar = false;
  }

  private openDetail(p: RemotePost): void {
    goWith('pages/PostDetail', { 'postJson': CirclesApi.encodePost(p) });
  }

  @Builder
  placeChip(place: string) {
    Row() {
      Image($r('app.media.ic_tool_map'))
        .width(13)
        .height(13)
      Text(place)
        .fontFamily('monospace')
        .fontSize(11.5)
        .fontColor(TINT_FG[3])
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ left: 5 })
    }
    .padding({ left: 10, right: 10, top: 5, bottom: 5 })
    .backgroundColor(TINT_BG[3])
    .borderRadius(999)
  }

  @Builder
  postCard(p: RemotePost) {
    Column() {
      Row() {
        AvatarView({
          ownerId: p.ownerId,
          name: this.name,
          url: p.authorAvatar,
          avatarSize: 30,
          textSize: 12
        })
        Column() {
          Text(this.name)
            .fontSize(13.5)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.ink())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(friendlyTime(p.createdAt))
            .fontFamily('monospace')
            .fontSize(10)
            .fontColor(this.ink3())
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 9 })
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ bottom: 9 })

      Text(this.bodyOf(p))
        .fontSize(14.5)
        .fontColor(this.ink2())
        .lineHeight(22.5)
        .width('100%')

      if (this.placeOf(p).length > 0) {
        Row() {
          this.placeChip(this.placeOf(p))
        }
        .width('100%')
        .margin({ top: 9 })
      }

      if (p.images.length > 0) {
        Image(p.images[0])
          .width('100%')
          .height(140)
          .objectFit(ImageFit.Cover)
          .borderRadius(12)
          .backgroundColor(pal(this.isDark).segTrack)
          .margin({ top: 10 })
      }

      Text(p.circle)
        .fontSize(10.5)
        .fontColor(circleFg(p.circle))
        .padding({ left: 9, right: 9, top: 4, bottom: 4 })
        .backgroundColor(circleBg(p.circle))
        .borderRadius(999)
        .margin({ top: 11 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 15, right: 15, top: 14, bottom: 14 })
    .backgroundColor(this.card())
    .borderRadius(18)
    .margin({ bottom: 10 })
    .onClick(() => {
      this.openDetail(p);
    })
  }

  @Builder
  avatarMenuOverlay() {
    Column() {
      Column() {
        Text('设置头像')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.ink())
          .width('100%')
          .margin({ bottom: 8 })

        Text('从相册选择')
          .fontSize(15)
          .fontColor(this.ink())
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .onClick(() => {
            this.avatarMenu = false;
            this.pickAvatar();
          })
        Divider().strokeWidth(1).color(pal(this.isDark).line)
        Text('恢复默认头像')
          .fontSize(15)
          .fontColor(this.ink())
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .onClick(() => {
            this.avatarMenu = false;
            this.clearAvatar();
          })
        Divider().strokeWidth(1).color(pal(this.isDark).line)
        Text('取消')
          .fontSize(14)
          .fontColor(this.ink2())
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .onClick(() => {
            this.avatarMenu = false;
          })
      }
      .width('86%')
      .padding({ left: 20, right: 20, top: 16, bottom: 6 })
      .backgroundColor(pal(this.isDark).bg)
      .borderRadius(20)
      .onClick(() => {
      })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#80000000')
    .onClick(() => {
      this.avatarMenu = false;
    })
  }

  build() {
    Stack() {
      Column() {
        PageHeader({
          title: '个人主页',
          subtitle: this.subtitleText(),
          actionText: this.isMe() ? '换头像' : '',
          onAction: () => {
            this.avatarMenu = true;
          }
        })

        Scroll() {
          Column() {
            // 个人信息卡
            Row() {
              Stack() {
                AvatarView({
                  ownerId: this.ownerId,
                  name: this.name,
                  url: this.avatarUrl,
                  avatarSize: 68,
                  textSize: 24
                })
              }
              .onClick(() => {
                if (this.isMe()) {
                  this.avatarMenu = true;
                }
              })

              Column() {
                Text(this.name)
                  .fontSize(21)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.ink())
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                Text(this.countText())
                  .fontFamily('monospace')
                  .fontSize(11)
                  .fontColor(this.ink3())
                  .margin({ top: 6 })
                  .width('100%')
                if (this.isMe()) {
                  Text('这是我')
                    .fontSize(10.5)
                    .fontColor(TINT_FG[0])
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                    .backgroundColor(TINT_BG[0])
                    .borderRadius(999)
                    .margin({ top: 6 })
                }
              }
              .alignItems(HorizontalAlign.Start)
              .margin({ left: 14 })
              .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .padding({ left: 18, right: 18, top: 16, bottom: 16 })
            .backgroundColor(this.isDark ? this.card() : '#FFFFFF')
            .borderRadius(18)

            // TA 的动态
            Column() {
              if (this.loading && this.posts.length === 0) {
                Text('加载中…')
                  .fontSize(14)
                  .fontColor(this.ink3())
                  .textAlign(TextAlign.Center)
                  .width('100%')
                  .padding({ top: 40, bottom: 40 })
              } else if (this.err.length > 0 && this.posts.length === 0) {
                Column() {
                  Text(this.err)
                    .fontSize(12)
                    .fontColor(this.ink3())
                    .textAlign(TextAlign.Center)
                  Text('重试')
                    .fontSize(13)
                    .fontColor(pal(this.isDark).accent)
                    .margin({ top: 10 })
                    .onClick(() => {
                      this.loadPosts();
                    })
                }
                .width('100%')
                .padding({ top: 30, bottom: 30 })
              } else if (this.posts.length === 0) {
                Text('还没有发表过动态')
                  .fontSize(14)
                  .fontColor(this.ink3())
                  .textAlign(TextAlign.Center)
                  .width('100%')
                  .padding({ top: 40, bottom: 40 })
              } else {
                ForEach(this.posts, (p: RemotePost) => {
                  this.postCard(p)
                }, (p: RemotePost) => '' + p.id + '-' + p.likeCount + '-' + p.circle + '-' + p.content)
              }
            }
            .width('100%')
            .margin({ top: 22 })
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 8, bottom: 24 })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(pal(this.isDark).bg)

      if (this.avatarMenu) {
        this.avatarMenuOverlay()
      }
    }
    .width('100%')
    .height('100%')
  }
}
