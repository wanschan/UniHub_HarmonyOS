import { AuthStore } from '../auth/AuthStore';
import { CirclesApi, RemotePost } from '../data/CirclesApi';
import { LibraryStore } from '../data/LibraryStore';
import { pal, TINT_BG, TINT_FG } from '../common/Theme';
import { confirmDialog, go, goWith, toast } from '../common/Ui';

class CircleDef {
  name: string;
  meta: string;
  icon: Resource;
  bg: string;
  tagFg: string;

  constructor(name: string, meta: string, icon: Resource, bg: string, tagFg: string) {
    this.name = name;
    this.meta = meta;
    this.icon = icon;
    this.bg = bg;
    this.tagFg = tagFg;
  }
}

const CIRCLES: CircleDef[] = [
  new CircleDef('学习互助', '学习 · 资料 · 打卡', $r('app.media.ic_book'), TINT_BG[0], TINT_FG[0]),
  new CircleDef('二手书市', '教材 · 闲置 · 求购', $r('app.media.ic_books'), TINT_BG[2], TINT_FG[2]),
  new CircleDef('美食探店', '食堂 · 校外 · 避坑', $r('app.media.ic_food'), TINT_BG[3], TINT_FG[3]),
  new CircleDef('电竞开黑', '组队 · 赛事 · 心得', $r('app.media.ic_gamepad'), TINT_BG[4], TINT_FG[4])
];

function circleOf(name: string): CircleDef {
  for (let i = 0; i < CIRCLES.length; i++) {
    if (CIRCLES[i].name === name) {
      return CIRCLES[i];
    }
  }
  return CIRCLES[0];
}

function avatarIdx(ownerId: string): number {
  let h = 0;
  for (let i = 0; i < ownerId.length; i++) {
    h = (h * 31 + ownerId.charCodeAt(i)) % 1000003;
  }
  h = h < 0 ? -h : h;
  return h % 6;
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

/** 圈子页（对应 Android CirclesPage）：Circles 页头 + 四圈子卡片 + 发布入口 + 最新/最热 + 动态流 */
@Component
export struct CirclesView {
  @StorageProp('isDark') isDark: boolean = false;
  @Prop @Watch('onTickChange') tick: number = 0;
  @State posts: RemotePost[] = [];
  @State active: string = '';
  @State hotSort: boolean = false;
  @State loading: boolean = false;
  @State err: string = '';
  private myId: string = '';

  aboutToAppear(): void {
    this.myId = AuthStore.email();
    this.reload();
  }

  onTickChange(): void {
    this.myId = AuthStore.email();
    this.reload();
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

  private cardBg(): string {
    return this.isDark ? pal(true).card : '#FFFFFF';
  }

  async reload(): Promise<void> {
    if (this.loading) {
      return;
    }
    this.loading = true;
    this.err = '';
    try {
      const list = await CirclesApi.listPosts(this.active, this.hotSort ? 'hot' : 'latest', this.myId);
      this.posts = list;
    } catch (e) {
      const er = e as Error;
      this.err = er.message;
    }
    this.loading = false;
  }

  private applyCircle(name: string): void {
    this.active = name;
    this.reload();
  }

  private setSort(hot: boolean): void {
    this.hotSort = hot;
    this.reload();
  }

  private async like(post: RemotePost): Promise<void> {
    if (this.myId.trim().length === 0) {
      toast('请先登录');
      return;
    }
    try {
      await CirclesApi.like(post.id, this.myId, !post.likedByMe);
      await this.reload();
    } catch (e) {
      const er = e as Error;
      toast('操作失败：' + er.message);
    }
  }

  private async askDelete(post: RemotePost): Promise<void> {
    const ok = await confirmDialog('删除动态', '删除后不可恢复，确定要删除这条动态吗？');
    if (!ok) {
      return;
    }
    try {
      await CirclesApi.deletePost(post.id, this.myId);
      toast('已删除');
      await this.reload();
    } catch (e) {
      const er = e as Error;
      toast('删除失败：' + er.message);
    }
  }

  private openDetail(post: RemotePost): void {
    goWith('pages/PostDetail', { 'postJson': CirclesApi.encodePost(post) });
  }

  private bodyOf(post: RemotePost): string {
    return LibraryStore.splitLink(post.content).body;
  }

  private linkedId(post: RemotePost): string {
    return LibraryStore.splitLink(post.content).itemId;
  }

  private linkedTitle(post: RemotePost): string {
    return LibraryStore.splitLink(post.content).itemTitle;
  }

  /** 点动态里的资料卡片：带 openId 跳到资料库页，自动打开对应资料详情 */
  private openLibrary(id: string): void {
    if (id.length === 0) {
      return;
    }
    goWith('pages/Library', { 'openId': id });
  }

  private feedTitle(): string {
    if (this.active.length > 0 && this.hotSort) {
      return '「' + this.active + '」热门动态';
    }
    if (this.active.length > 0) {
      return '「' + this.active + '」最新动态';
    }
    if (this.hotSort) {
      return '热门动态';
    }
    return '最新动态';
  }

  private pairs(): CircleDef[][] {
    const out: CircleDef[][] = [];
    for (let i = 0; i < CIRCLES.length; i += 2) {
      const row: CircleDef[] = [CIRCLES[i]];
      if (i + 1 < CIRCLES.length) {
        row.push(CIRCLES[i + 1]);
      }
      out.push(row);
    }
    return out;
  }

  // ------------------------------------------------------------ 页头

  @Builder
  head() {
    Column() {
      Text('Circles')
        .fontFamily('monospace')
        .fontSize(15)
        .letterSpacing(1.05)
        .fontColor(this.ink2())
      Text('圈子')
        .fontSize(34)
        .fontColor(this.ink())
        .letterSpacing(-0.68)
        .margin({ top: 6 })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ left: 20, right: 20, top: 56 })
  }

  // ------------------------------------------------------------ 圈子卡片

  @Builder
  circleCard(c: CircleDef, col: number) {
    Column() {
      Stack() {
        Image(c.icon)
          .width(20)
          .height(20)
      }
      .width(34)
      .height(34)
      .borderRadius(9)
      .backgroundColor(c.bg)

      Text(c.name)
        .fontSize(15.5)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.ink())
        .margin({ top: 11 })

      Text(c.meta)
        .fontFamily('monospace')
        .fontSize(10.5)
        .fontColor(this.ink3())
        .margin({ top: 4 })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .alignItems(HorizontalAlign.Start)
    .layoutWeight(1)
    .padding({ left: 12, right: 12, top: 13, bottom: 12 })
    .borderRadius(15)
    .backgroundColor(this.cardBg())
    .border({
      width: this.active === c.name ? 1.5 : 1,
      color: this.active === c.name ? this.ink() : (this.isDark ? pal(true).hairline2 : pal(false).hairline)
    })
    .margin(col === 0 ? { right: 6 } : { left: 6 })
    .onClick(() => {
      this.applyCircle(this.active === c.name ? '' : c.name);
    })
  }

  // ------------------------------------------------------------ 发布入口

  @Builder
  composer() {
    Row() {
      Stack() {
        Text(AuthStore.initial())
          .fontSize(13)
          .fontColor('#26374F')
      }
      .width(32)
      .height(32)
      .borderRadius(16)
      .backgroundColor('#DFE7F5')

      Text('  分享你在校园里的新鲜事…')
        .fontSize(14)
        .fontColor(this.ink3())
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Text('发布')
        .fontSize(12.5)
        .fontColor(pal(this.isDark).onInk)
        .textAlign(TextAlign.Center)
        .padding({ left: 13, right: 13, top: 6, bottom: 6 })
        .backgroundColor(this.ink())
        .borderRadius(999)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 11, right: 11, top: 9, bottom: 9 })
    .borderRadius(16)
    .backgroundColor(this.cardBg())
    .border({ width: this.isDark ? 1 : 0, color: pal(true).hairline2 })
    .onClick(() => {
      go('pages/ComposePost');
    })
  }

  // ------------------------------------------------------------ 排序

  @Builder
  sortPill(label: string, on: boolean) {
    Text(label)
      .fontSize(13)
      .fontWeight(on ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(on ? pal(this.isDark).onInk : this.ink2())
      .textAlign(TextAlign.Center)
      .width('100%')
      .padding({ top: 9, bottom: 9 })
      .borderRadius(9)
      .backgroundColor(on ? this.ink() : '#00000000')
  }

  // ------------------------------------------------------------ 动态卡片

  @Builder
  postCard(post: RemotePost) {
    Column() {
      // 作者行
      Row() {
        Stack() {
          Text(post.authorName.length > 0 ? post.authorName.substring(0, 1).toUpperCase() : '?')
            .fontSize(13)
            .fontColor(TINT_FG[avatarIdx(post.ownerId)])
        }
        .width(34)
        .height(34)
        .borderRadius(17)
        .backgroundColor(TINT_BG[avatarIdx(post.ownerId)])

        Column() {
          Text(post.authorName.length > 0 ? post.authorName : '同学')
            .fontSize(14.5)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.ink())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(friendlyTime(post.createdAt))
            .fontFamily('monospace')
            .fontSize(10.5)
            .fontColor(this.ink3())
            .margin({ top: 3 })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 10 })
        .layoutWeight(1)

        Text(post.ownerId === this.myId && this.myId.length > 0 ? '删除' : '举报')
          .fontSize(11.5)
          .fontColor(post.ownerId === this.myId && this.myId.length > 0 ? '#7A3823' : this.ink3())
          .padding({ left: 8, right: 4, top: 4, bottom: 4 })
          .onClick(() => {
            if (post.ownerId === this.myId && this.myId.length > 0) {
              this.askDelete(post);
            } else {
              toast('已收到举报，我们会尽快处理');
            }
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ bottom: 10 })

      // 正文
      Text(this.bodyOf(post))
        .fontSize(14.5)
        .fontColor(this.ink2())
        .lineHeight(22.5)
        .width('100%')

      // 关联的资料库资料
      if (this.linkedId(post).length > 0) {
        Row() {
          Text('资料')
            .fontSize(10)
            .fontWeight(FontWeight.Bold)
            .fontColor(pal(this.isDark).onInk)
            .textAlign(TextAlign.Center)
            .width(34)
            .height(34)
            .borderRadius(9)
            .backgroundColor(this.ink())

          Column() {
            Text('《' + this.linkedTitle(post) + '》')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.ink())
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
            Text('资料库 · 点击查看')
              .fontSize(10.5)
              .fontColor(this.ink3())
              .margin({ top: 3 })
              .width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .margin({ left: 10 })
          .layoutWeight(1)

          Text('→')
            .fontSize(14)
            .fontColor(this.ink3())
            .margin({ left: 6 })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ left: 10, right: 10, top: 9, bottom: 9 })
        .backgroundColor(pal(this.isDark).segTrack)
        .borderRadius(12)
        .margin({ top: 10 })
        .onClick(() => {
          this.openLibrary(this.linkedId(post));
        })
      }

      // 首图
      if (post.images.length > 0) {
        Stack({ alignContent: Alignment.BottomEnd }) {
          Image(post.images[0])
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Cover)
            .borderRadius(14)
          if (post.images.length > 1) {
            Text('1 / ' + post.images.length)
              .fontFamily('monospace')
              .fontSize(11)
              .fontColor('#FFFFFF')
              .backgroundColor('#96000000')
              .borderRadius(999)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              .margin({ right: 8, bottom: 8 })
          }
        }
        .width('100%')
        .height(150)
        .borderRadius(14)
        .backgroundColor(circleOf(post.circle).bg)
        .margin({ top: 12 })
        .onClick(() => {
          this.openDetail(post);
        })
      }

      // 底部：圈子标签 + 点赞
      Row() {
        Text(circleOf(post.circle).name)
          .fontSize(11)
          .fontColor(circleOf(post.circle).tagFg)
          .padding({ left: 9, right: 9, top: 5, bottom: 5 })
          .backgroundColor(circleOf(post.circle).bg)
          .borderRadius(999)

        Blank()

        Row() {
          Image(post.likedByMe ? $r('app.media.ic_like_on') : $r('app.media.ic_like_off'))
            .width(18)
            .height(18)
          Text('' + post.likeCount)
            .fontFamily('monospace')
            .fontSize(11.5)
            .fontColor(post.likedByMe ? this.accent() : this.ink3())
            .margin({ left: 5 })
        }
        .padding({ left: 10, right: 10, top: 4, bottom: 4 })
        .onClick(() => {
          this.like(post);
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ top: 12 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 15, right: 15, top: 14, bottom: 13 })
    .borderRadius(18)
    .backgroundColor(pal(this.isDark).card)
    .margin({ bottom: 10 })
    .onClick(() => {
      this.openDetail(post);
    })
  }

  build() {
    Column() {
      this.head()

      Scroll() {
        Column() {
          // 圈子卡片 2×2
          Column() {
            ForEach(this.pairs(), (row: CircleDef[], rIdx: number) => {
              Row() {
                ForEach(row, (c: CircleDef, cIdx: number) => {
                  this.circleCard(c, cIdx)
                }, (c: CircleDef, cIdx: number) => c.name + '-' + cIdx)
              }
              .width('100%')
              .alignItems(VerticalAlign.Top)
              .margin({ top: 12 })
            }, (row: CircleDef[], rIdx: number) => 'circleRow' + rIdx)
          }
          .width('100%')
          .padding({ top: 22 })

          // 发布入口
          Column() {
            this.composer()
          }
          .width('100%')
          .margin({ top: 22 })

          // 动态标题 + 查看全部
          Row() {
            Text(this.feedTitle())
              .fontSize(16.5)
              .fontColor(this.ink())
              .layoutWeight(1)

            if (this.active.length > 0) {
              Text('查看全部')
                .fontSize(14.5)
                .fontColor(this.accent())
                .decoration({ type: TextDecorationType.Underline, color: this.accent() })
                .onClick(() => {
                  this.applyCircle('');
                })
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .padding({ top: 24, bottom: 12 })

          // 最新 / 最热
          Row() {
            Column() {
              this.sortPill('最新', !this.hotSort)
            }
            .layoutWeight(1)
            .onClick(() => {
              this.setSort(false);
            })

            Column() {
              this.sortPill('最热', this.hotSort)
            }
            .layoutWeight(1)
            .onClick(() => {
              this.setSort(true);
            })
          }
          .width('100%')
          .padding({ bottom: 12 })
          .backgroundColor(pal(this.isDark).segTrack)
          .borderRadius(11)

          // 动态列表
          if (this.loading && this.posts.length === 0) {
            Text('加载中…')
              .fontSize(14)
              .fontColor(this.ink3())
              .textAlign(TextAlign.Center)
              .width('100%')
              .padding({ top: 40, bottom: 40 })
          } else if (this.err.length > 0 && this.posts.length === 0) {
            Column() {
              Text('圈子加载失败')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.ink())
              Text(this.err)
                .fontSize(12)
                .fontColor(this.ink3())
                .textAlign(TextAlign.Center)
                .margin({ top: 6 })
              Text('重试')
                .fontSize(13)
                .fontColor(this.accent())
                .margin({ top: 12 })
                .onClick(() => {
                  this.reload();
                })
            }
            .width('100%')
            .padding({ top: 30, bottom: 30 })
          } else if (this.posts.length === 0) {
            Text('还没有动态，来发第一条吧')
              .fontSize(14)
              .fontColor(this.ink3())
              .textAlign(TextAlign.Center)
              .width('100%')
              .padding({ top: 40, bottom: 40 })
          } else {
            Column() {
              ForEach(this.posts, (post: RemotePost) => {
                this.postCard(post)
              }, (post: RemotePost) => '' + post.id + '-' + post.likeCount + '-' + (post.likedByMe ? '1' : '0'))
            }
            .width('100%')
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 20, right: 20, top: 4, bottom: 112 })
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
  }
}
