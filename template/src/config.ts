import { z } from 'zod';

/** The configuration of an environment, written by public/config.js at deployment. */
const configSchema = z.object({
  environment: z.enum(['local', 'staging', 'production']),
});

export type AppConfig = z.infer<typeof configSchema>;

export type ConfigResult = { ok: true; config: AppConfig } | { ok: false; issues: string[] };

declare global {
  interface Window {
    /** Set by public/config.js, before the app starts. */
    __APP_CONFIG__?: unknown;
  }
}

/** Checks the configuration; an invalid one lists what is wrong instead of starting half broken. */
export function readConfig(raw: unknown): ConfigResult {
  const parsed = configSchema.safeParse(raw);
  if (parsed.success) return { ok: true, config: parsed.data };
  return {
    ok: false,
    issues: parsed.error.issues.map(
      (issue) => `${issue.path.join('.') || '(config)'} : ${issue.message}`,
    ),
  };
}
