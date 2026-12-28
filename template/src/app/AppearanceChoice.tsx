import { AppearanceMenu } from '@marblestudio/ui';
import { useTranslation } from 'react-i18next';
import { theme } from './theme';

/** Light, dark or system, for the header. */
export function AppearanceChoice() {
  const { t } = useTranslation('app');
  return (
    <AppearanceMenu
      theme={theme}
      label={t('appearance.label')}
      lightLabel={t('appearance.light')}
      darkLabel={t('appearance.dark')}
      systemLabel={t('appearance.system')}
    />
  );
}
