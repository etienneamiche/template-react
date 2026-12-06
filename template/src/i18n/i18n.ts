import i18n from 'i18next';
import { initReactI18next } from 'react-i18next';
import { z } from 'zod';
import app from './fr/app.json';
import common from './fr/common.json';
import contact from './fr/contact.json';

/** One namespace per feature, plus `common` for the app's shell and `app` for the pages of
    src/app, which belong to the template. Adding a language only takes its JSON files. */
export const defaultNS = 'common';
export const resources = { fr: { app, common, contact } } as const;

void i18n.use(initReactI18next).init({
  lng: 'fr',
  fallbackLng: 'fr',
  defaultNS,
  resources,
  interpolation: { escapeValue: false },
});

// The messages of zod that reach the screen (an invalid /config.js), in the same language.
z.config(z.locales.fr());

export { i18n };
