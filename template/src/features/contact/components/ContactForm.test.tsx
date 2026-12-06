import { Toaster } from '@marblestudio/ui';
import { render, screen, waitFor } from '@testing-library/react';
import { userEvent } from '@testing-library/user-event';
import { describe, expect, it } from 'vitest';
import { ContactForm } from './ContactForm';

describe('ContactForm', () => {
  it('shows each error on its field', async () => {
    const user = userEvent.setup();
    render(<ContactForm />);
    await user.click(screen.getByRole('button', { name: 'Envoyer' }));

    // Each field points to its message once the message is rendered.
    await waitFor(() => {
      expect(screen.getByRole('textbox', { name: 'Nom' })).toHaveAccessibleDescription(
        'Saisissez au moins 2 caractères.',
      );
      expect(screen.getByRole('combobox', { name: 'Sujet' })).toHaveAccessibleDescription(
        'Choisissez un sujet.',
      );
      expect(screen.getByRole('textbox', { name: 'Message' })).toHaveAccessibleDescription(
        'Dix caractères au moins. Écrivez au moins 10 caractères.',
      );
    });
  });

  it('starts on the subject it is given, and confirms a valid message', async () => {
    const user = userEvent.setup();
    render(
      <>
        <ContactForm subject="bug" />
        <Toaster containerLabel="Notifications" closeLabel="Fermer" />
      </>,
    );
    expect(screen.getByRole('combobox', { name: 'Sujet' })).toHaveTextContent('Un problème');

    await user.type(screen.getByRole('textbox', { name: 'Nom' }), 'Ada');
    await user.type(screen.getByRole('textbox', { name: 'E-mail' }), 'ada@example.com');
    await user.type(
      screen.getByRole('textbox', { name: 'Message' }),
      'La page des factures est vide.',
    );
    await user.click(screen.getByRole('checkbox', { name: "J'accepte d'être recontacté" }));
    await user.click(screen.getByRole('button', { name: 'Envoyer' }));

    expect(await screen.findByText('Merci, votre message est prêt.')).toBeInTheDocument();
  });
});
