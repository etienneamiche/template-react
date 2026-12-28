import { useAppearance } from '@marblestudio/ui';
import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { App } from './app/App';
import { ConfigError } from './app/ConfigError';
import { theme } from './app/theme';
import { readConfig } from './config';
import './i18n/i18n';
import './index.css';

const root = document.getElementById('root');
if (!root) throw new Error('index.html has no #root element');

const result = readConfig(window.__APP_CONFIG__);

/** Applies the light or dark mode to every page, even those without the header and its menu. */
function Root() {
  useAppearance(theme);
  return result.ok ? <App config={result.config} /> : <ConfigError issues={result.issues} />;
}

createRoot(root).render(
  <StrictMode>
    <Root />
  </StrictMode>,
);
