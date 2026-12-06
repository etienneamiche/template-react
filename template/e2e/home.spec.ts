import AxeBuilder from '@axe-core/playwright';
import { expect, test } from '@playwright/test';

/** The critical path of the base: the home page, then the contact form and its errors, each
    checked by axe, in the light and the dark scheme of the theme. */
for (const colorScheme of ['light', 'dark'] as const) {
  test(`home and contact pages, without accessibility violations (${colorScheme})`, async ({
    page,
  }) => {
    await page.emulateMedia({ colorScheme });
    await page.goto('/');
    await expect(page.getByRole('heading', { name: 'Bienvenue' })).toBeVisible();
    expect((await new AxeBuilder({ page }).analyze()).violations).toEqual([]);

    await page.getByRole('link', { name: 'Proposer une idée' }).click();
    await page.getByRole('button', { name: 'Envoyer' }).click();
    await expect(page.getByText('Saisissez au moins 2 caractères.')).toBeVisible();
    expect((await new AxeBuilder({ page }).analyze()).violations).toEqual([]);
  });
}
