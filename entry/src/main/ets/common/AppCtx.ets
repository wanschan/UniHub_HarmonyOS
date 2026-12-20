import { common } from '@kit.AbilityKit';

/** 应用上下文持有者：EntryAbility.onCreate 里赋值，供数据层 / 文件层取 filesDir */
export class AppCtx {
  private static context: common.UIAbilityContext | null = null;

  static set(ctx: common.UIAbilityContext): void {
    AppCtx.context = ctx;
  }

  static get(): common.UIAbilityContext | null {
    return AppCtx.context;
  }

  static filesDir(): string {
    return AppCtx.context === null ? '' : AppCtx.context.filesDir;
  }
}
