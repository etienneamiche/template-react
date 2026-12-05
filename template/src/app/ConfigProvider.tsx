import { createContext, type ReactNode, use } from 'react';
import type { AppConfig } from '@/config';

const ConfigContext = createContext<AppConfig | null>(null);

/** Gives the checked configuration to the app. */
export function ConfigProvider({ config, children }: { config: AppConfig; children: ReactNode }) {
  return <ConfigContext value={config}>{children}</ConfigContext>;
}

export function useConfig(): AppConfig {
  const config = use(ConfigContext);
  if (!config) throw new Error('useConfig must be used inside a ConfigProvider.');
  return config;
}
