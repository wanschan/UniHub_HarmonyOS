// 由 Android 工程 local.properties 迁移来的本机配置（等同于原 BuildConfig 注入）。
// 这个文件包含本机密钥，不要提交到公开仓库（已写入 .gitignore）。
export class Config {
  static readonly BREVO_API_KEY: string = "";
  static readonly BREVO_SENDER_EMAIL: string = "your-email@example.com";
  static readonly BREVO_SENDER_NAME: string = "UniHub";
  static readonly SUPABASE_URL: string = "https://your-project.supabase.co";
  static readonly SUPABASE_ANON_KEY: string = "your-supabase-anon-key";
  static readonly PLUGIN_REPO_BASE: string = "https://wanschan.github.io/unihub/plugins";
  static readonly DEEPSEEK_API_KEY: string = "";
  static readonly DEEPSEEK_MODEL: string = "deepseek-flash";
  static readonly DEEPSEEK_BASE_URL: string = "https://api.deepseek.com";
  static readonly VERSION_NAME: string = "26w51e";
}
