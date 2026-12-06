import { buttonVariants } from '@marblestudio/ui';
import { createFileRoute, Link } from '@tanstack/react-router';
import { ArrowRightIcon } from 'lucide-react';
import { useTranslation } from 'react-i18next';

export const Route = createFileRoute('/')({ component: Home });

function Home() {
  const { t } = useTranslation();
  return (
    <section className="grid max-w-2xl gap-4">
      <h1 className="font-semibold text-3xl">{t('home.title')}</h1>
      <p className="text-muted-foreground">{t('home.text')}</p>
      <Link
        to="/contact"
        search={{ subject: 'idea' }}
        className={buttonVariants({ className: 'w-fit' })}
      >
        {t('home.cta')}
        <ArrowRightIcon aria-hidden="true" />
      </Link>
    </section>
  );
}
