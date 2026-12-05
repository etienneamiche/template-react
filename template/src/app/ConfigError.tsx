import { Alert, AlertDescription, AlertTitle } from '@marblestudio/ui';
import { useTranslation } from 'react-i18next';

/** Shown instead of the app when /config.js is missing or invalid. */
export function ConfigError({ issues }: { issues: string[] }) {
  const { t } = useTranslation();
  return (
    <main className="mx-auto grid max-w-2xl gap-4 p-8">
      <Alert variant="destructive">
        <AlertTitle>{t('configError.title')}</AlertTitle>
        <AlertDescription>
          <p>{t('configError.text')}</p>
          <ul className="list-disc pl-5">
            {issues.map((issue) => (
              <li key={issue}>{issue}</li>
            ))}
          </ul>
        </AlertDescription>
      </Alert>
    </main>
  );
}
