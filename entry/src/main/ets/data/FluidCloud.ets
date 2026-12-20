import { CourseItem, TimetableStore } from './TimetableStore';

/** 课程表流体云快照（对应 Android FluidCloud.Snapshot） */
export class FluidSnapshot {
  time: string;
  place: string;
  course: string;
  countdown: string;
  empty: boolean;
  dndOn: boolean;

  constructor(time: string, place: string, course: string, countdown: string,
    empty: boolean = false, dndOn: boolean = false) {
    this.time = time;
    this.place = place;
    this.course = course;
    this.countdown = countdown;
    this.empty = empty;
    this.dndOn = dndOn;
  }

  static empty(): FluidSnapshot {
    return new FluidSnapshot('-', '-', '-', '-', true, false);
  }
}

/**
 * 课程表流体云快照（对应 Android FluidCloud）。
 * 取今天 + 当前周的下一节课（或正在上的那节），算出大字时间 / 地点、小字课程、倒计时。
 *
 * 说明：Android 版通过 NotificationManager 改系统免打扰，HarmonyOS 无等价的
 * 应用内直接切换接口，这里 dndOn() 恒为 false，卡片上不展示免打扰按钮。
 */
export class FluidCloud {
  static snapshot(): FluidSnapshot {
    const base = FluidCloud.compute();
    return new FluidSnapshot(base.time, base.place, base.course, base.countdown, base.empty, false);
  }

  private static compute(): FluidSnapshot {
    const courses = TimetableStore.load();
    if (courses.length === 0) {
      return FluidSnapshot.empty();
    }

    const now = Date.now();
    const day = TimetableStore.todayDay(now);
    const week = TimetableStore.currentWeek();
    const nowMin = TimetableStore.nowMinute(now);

    const todays: CourseItem[] = [];
    for (let i = 0; i < courses.length; i++) {
      const c = courses[i];
      if (c.day === day && TimetableStore.weekMatches(c.weeks, week)) {
        todays.push(c);
      }
    }
    if (todays.length === 0) {
      return FluidSnapshot.empty();
    }
    todays.sort((a: CourseItem, b: CourseItem) => a.start - b.start);

    const startMin = (c: CourseItem): number => TimetableStore.periodStartMin(c.start);
    const endMin = (c: CourseItem): number => TimetableStore.periodEndMin(c.start + c.span - 1);

    let target: CourseItem | null = null;
    for (let i = 0; i < todays.length; i++) {
      if (nowMin < startMin(todays[i])) {
        target = todays[i];
        break;
      }
    }
    if (target === null) {
      for (let i = 0; i < todays.length; i++) {
        const c = todays[i];
        if (nowMin >= startMin(c) && nowMin < endMin(c)) {
          target = c;
          break;
        }
      }
    }
    if (target === null) {
      return new FluidSnapshot('-', '-', '-', '今日课程已结束', false, false);
    }

    const left = startMin(target) - nowMin;
    let countdown = '';
    if (left >= 1 && left <= 59) {
      countdown = '还有 ' + left + ' 分钟上课';
    } else if (left >= 60) {
      countdown = '还有 ' + Math.floor(left / 60) + ' 小时 ' + (left % 60) + ' 分钟上课';
    } else {
      countdown = TimetableStore.formatHhmm(startMin(target)) + ' 正在上课';
    }
    return new FluidSnapshot(
      TimetableStore.formatHhmm(startMin(target)) + ' – ' + TimetableStore.formatHhmm(endMin(target)),
      target.place.trim().length > 0 ? target.place : '-',
      target.name,
      countdown,
      false,
      false
    );
  }

  static dndOn(): boolean {
    return false;
  }

  static dndGranted(): boolean {
    return false;
  }

  static setDnd(_on: boolean): boolean {
    return false;
  }
}
