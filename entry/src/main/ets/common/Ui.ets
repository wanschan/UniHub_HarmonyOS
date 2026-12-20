import { promptAction, router } from '@kit.ArkUI';

/** 轻提示 */
export function toast(msg: string): void {
  try {
    promptAction.showToast({ message: msg, duration: 1800 });
  } catch (err) {
  }
}

/** 打开新页面 */
export function go(url: string): void {
  router.pushUrl({ url: url }).catch(() => {
  });
}

/** 带参数打开新页面 */
export function goWith(url: string, params: Record<string, Object>): void {
  router.pushUrl({ url: url, params: params }).catch(() => {
  });
}

/** 替换当前页面 */
export function replaceWith(url: string): void {
  router.replaceUrl({ url: url }).catch(() => {
  });
}

/** 返回上一页 */
export function back(): void {
  try {
    router.back();
  } catch (err) {
  }
}

/** 确认对话框：点「确定」resolve(true) */
export function confirmDialog(title: string, message: string): Promise<boolean> {
  return new Promise<boolean>((resolve: (v: boolean) => void) => {
    promptAction.showDialog({
      title: title,
      message: message,
      buttons: [
        { text: '取消', color: '#8A8F97' },
        { text: '确定', color: '#E8663A' }
      ]
    }).then((res: promptAction.ShowDialogSuccessResponse) => {
      resolve(res.index === 1);
    }).catch(() => {
      resolve(false);
    });
  });
}

const MONTHS_EN: string[] = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];

/** 日期文案（对应 Android widget.todayText：MMMM d，yyyy） */
export function todayText(d: Date = new Date()): string {
  return MONTHS_EN[d.getMonth()] + ' ' + d.getDate() + '，' + d.getFullYear();
}

export function pad2(v: number): string {
  return v < 10 ? '0' + v : '' + v;
}
