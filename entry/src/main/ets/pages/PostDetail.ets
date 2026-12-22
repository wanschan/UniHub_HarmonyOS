import { router } from '@kit.ArkUI';
import { pal, TINT_BG, TINT_FG } from '../common/Theme';
import { back, confirmDialog, goWith, toast } from '../common/Ui';
import { jStr } from '../common/JsonUtil';
import { AuthStore } from '../auth/AuthStore';
import { CirclesApi, RemotePost } from '../data/CirclesApi';
import { LibraryStore } from '../data/LibraryStore';
import { PlaceStore } from '../data/PlaceStore';
import { AvatarView } from '../views/AvatarView';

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

function fullTime(iso: string): string {
  if (iso.length === 0) {
    return '';
  }
  const clean = iso.split('.')[0].replace('Z', '');
  const t = new Date(clean).getTime();
  if (Number.isNaN(t)) {
    return iso;
  }
  const d = new Date(t);
  const hh = d.getHours() < 10 ? '0' + d.getHours() : '' + d.getHours();
  const mm = d.getMinutes() < 10 ? '0' + d.getMinutes() : '' + d.getMinutes();
  return d.getFullYear() + '年' + (d.getMonth() + 1) + '月' + d.getDate() + '日 ' + hh + ':' + mm;
}

function copyWithLike(p: RemotePost, liked: boolean, likeCount: number): RemotePost {
  return new RemotePost(p.id, p.circle, p.authorName, p.ownerId, p.content, p.images,
    likeCount, p.commentCount, p.createdAt, liked, p.authorAvatar);
}

/** 动态详情页（对应 Android PostDetailActivity） */
@Entry
@Component
struct PostDetail {
  @StorageProp('isDark') isDark: boolean = false;
  @State post: RemotePost | null = null;
  @State fullImage: string = '';
  @State busy: boolean = false;

  aboutToAppear(): void {
    try {
      const params = router.getParams() as Record<string, Object>;
      if (params !== undefined && params !== null) {
        this.post = CirclesApi.decodePost(jStr(params['postJson']));
      }
    } catch (e) {
      this.post = null;
    }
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

  private mine(p: RemotePost): boolean {
    const me = AuthStore.email();
    return me.length > 0 && p.ownerId === me;
  }

  private bodyOf(p: RemotePost): string {
    return PlaceStore.splitPlace(LibraryStore.splitLink(p.content).body).body;
  }

  private placeOf(p: RemotePost): string {
    return PlaceStore.splitPlace(LibraryStore.splitLink(p.content).body).place;
  }

  private linkedId(p: RemotePost): string {
    return LibraryStore.splitLink(p.content).itemId;
  }

  private linkedTitle(p: RemotePost): string {
    return LibraryStore.splitLink(p.content).itemTitle;
  }

  /** 点头像 / 昵称进入发帖人主页 */
  private openAuthor(p: RemotePost): void {
    goWith('pages/UserProfile', {
      'ownerId': p.ownerId,
      'authorName': p.authorName,
      'avatarUrl': p.authorAvatar
    });
  }

  private openLibrary(id: string): void {
    if (id.length === 0) {
      return;
    }
    goWith('pages/Library', { 'openId': id });
  }

  private async toggleLike(): Promise<void> {
    const p = this.post;
    if (p === null || this.busy) {
      return;
    }
    if (!AuthStore.isLoggedIn()) {
      toast('请先登录');
      return;
    }
    const target = !p.likedByMe;
    const optimistic = target ? p.likeCount + 1 : Math.max(0, p.likeCount - 1);
    this.post = copyWithLike(p, target, optimistic);
    this.busy = true;
    try {
      const owner = AuthStore.email().length > 0 ? AuthStore.email() : 'anonymous';
      const n = await CirclesApi.like(p.id, owner, target);
      const cur = this.post;
      if (cur !== null) {
        this.post = copyWithLike(cur, target, n);
      }
    } catch (e) {
      const err = e as Error;
      const cur = this.post;
      if (cur !== null) {
        this.post = copyWithLike(cur, p.likedByMe, p.likeCount);
      }
      toast('操作失败：' + err.message);
    }
    this.busy = false;
  }

  private async askDelete(): Promise<void> {
    const p = this.post;
    if (p === null || this.busy) {
      return;
    }
    const ok = await confirmDialog('删除动态', '删除后不可恢复，确定要删除这条动态吗？');
    if (!ok) {
      return;
    }
    this.busy = true;
    try {
      const owner = AuthStore.email().length > 0 ? AuthStore.email() : 'anonymous';
      await CirclesApi.deletePost(p.id, owner);
      toast('已删除');
      this.post = null;
      back();
    } catch (e) {
      const err = e as Error;
      toast('删除失败：' + err.message);
    }
    this.busy = false;
  }

  @Builder
  actionBar(p: RemotePost) {
    Text(this.mine(p) ? '删除' : '举报')
      .fontSize(14.5)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.mine(p) ? TINT_FG[3] : this.ink())
      .textAlign(TextAlign.Center)
      .height(46)
      .width('100%')
      .backgroundColor(this.mine(p) ? TINT_BG[3] : pal(this.isDark).segTrack)
      .borderRadius(999)
      .onClick(() => {
        if (this.mine(p)) {
          this.askDelete();
        } else {
          toast('已收到举报，我们会尽快处理');
        }
      })
  }

  build() {
    Stack() {
      Column() {
        // 顶部
        Row() {
          Text('←')
            .fontSize(17)
            .fontColor(this.ink())
            .textAlign(TextAlign.Center)
            .width(38)
            .height(38)
            .borderRadius(999)
            .border({ width: 1.5, color: pal(this.isDark).line })
            .onClick(() => {
              back();
            })
          Text('动态详情')
            .fontSize(19)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.ink())
            .margin({ left: 14 })
            .layoutWeight(1)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ left: 18, right: 18, top: 10, bottom: 10 })

        if (this.post === null) {
          Text('动态不存在或已被删除')
            .fontSize(14)
            .fontColor(this.ink3())
            .textAlign(TextAlign.Center)
            .width('100%')
            .margin({ top: 60 })
        } else {
          Scroll() {
            Column() {
              Column() {
                // 作者：点头像 / 昵称进入发帖人主页
                Row() {
                  AvatarView({
                    ownerId: this.post.ownerId,
                    name: this.post.authorName,
                    url: this.post.authorAvatar,
                    avatarSize: 42,
                    textSize: 15
                  })

                  Column() {
                    Text(this.post.authorName.length > 0 ? this.post.authorName : '同学')
                      .fontSize(15.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.ink())
                    Text(fullTime(this.post.createdAt))
                      .fontSize(10.5)
                      .fontColor(this.ink3())
                      .margin({ top: 3 })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .margin({ left: 12 })
                  .layoutWeight(1)

                  Text('主页 ›')
                    .fontSize(11)
                    .fontColor(this.ink3())
                    .padding({ left: 6, right: 0, top: 4, bottom: 4 })
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  this.openAuthor(this.post as RemotePost);
                })

                // 圈子标签
                Text(this.post.circle)
                  .fontSize(11)
                  .fontColor(circleFg(this.post.circle))
                  .padding({ left: 9, right: 9, top: 5, bottom: 5 })
                  .backgroundColor(circleBg(this.post.circle))
                  .borderRadius(999)
                  .margin({ top: 14 })

                // 正文
                Text(this.bodyOf(this.post))
                  .fontSize(16)
                  .fontColor(this.ink())
                  .lineHeight(26)
                  .width('100%')
                  .margin({ top: 12 })

                // 地点标签
                if (this.placeOf(this.post).length > 0) {
                  Row() {
                    Image($r('app.media.ic_tool_map'))
                      .width(13)
                      .height(13)
                    Text(this.placeOf(this.post))
                      .fontFamily('monospace')
                      .fontSize(11.5)
                      .fontColor(TINT_FG[3])
                      .margin({ left: 5 })
                  }
                  .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                  .backgroundColor(TINT_BG[3])
                  .borderRadius(999)
                  .margin({ top: 12 })
                }

                // 关联的资料库资料
                if (this.linkedId(this.post).length > 0) {
                  Row() {
                    Text('资料')
                      .fontSize(10.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(pal(this.isDark).onInk)
                      .textAlign(TextAlign.Center)
                      .width(38)
                      .height(38)
                      .borderRadius(10)
                      .backgroundColor(this.ink())

                    Column() {
                      Text('《' + this.linkedTitle(this.post) + '》')
                        .fontSize(14)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.ink())
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .width('100%')
                      Text('资料库 · 点击查看资料详情')
                        .fontSize(10.5)
                        .fontColor(this.ink3())
                        .margin({ top: 3 })
                        .width('100%')
                    }
                    .alignItems(HorizontalAlign.Start)
                    .margin({ left: 10 })
                    .layoutWeight(1)

                    Text('→')
                      .fontSize(15)
                      .fontColor(this.ink3())
                      .margin({ left: 6 })
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                  .padding({ left: 12, right: 12, top: 10, bottom: 10 })
                  .backgroundColor(pal(this.isDark).segTrack)
                  .borderRadius(12)
                  .margin({ top: 12 })
                  .onClick(() => {
                    this.openLibrary(this.linkedId(this.post as RemotePost));
                  })
                }

                // 图片
                if (this.post.images.length > 0) {
                  Column() {
                    ForEach(this.post.images, (url: string, idx: number) => {
                      Image(url)
                        .width('100%')
                        .height(210)
                        .objectFit(ImageFit.Cover)
                        .borderRadius(14)
                        .backgroundColor(pal(this.isDark).segTrack)
                        .margin({ top: idx === 0 ? 12 : 8 })
                        .onClick(() => {
                          this.fullImage = url;
                        })
                    }, (url: string, idx: number) => idx + '-' + url)
                  }
                  .width('100%')
                }

                // 点赞
                Row() {
                  Text(this.post.likedByMe ? '♥ ' + this.post.likeCount : '♡ ' + this.post.likeCount)
                    .fontSize(13)
                    .fontColor(this.post.likedByMe ? this.accent() : this.ink3())
                    .padding({ left: 14, right: 14, top: 8, bottom: 8 })
                    .onClick(() => {
                      this.toggleLike();
                    })
                  Text('评论 ' + this.post.commentCount)
                    .fontSize(13)
                    .fontColor(this.ink3())
                    .margin({ left: 18 })
                }
                .width('100%')
                .margin({ top: 12 })
              }
              .width('100%')
              .padding(16)
              .backgroundColor(this.card())
              .borderRadius(18)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding({ left: 20, right: 20, top: 8, bottom: 16 })
            .alignItems(HorizontalAlign.Start)
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)

          // 底部操作
          Row() {
            this.actionBar(this.post)
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 8, bottom: 12 })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(pal(this.isDark).bg)

      // 全屏看图
      if (this.fullImage.length > 0) {
        Stack() {
          Image(this.fullImage)
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Contain)
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#CC000000')
        .onClick(() => {
          this.fullImage = '';
        })
      }
    }
    .width('100%')
    .height('100%')
  }
}
