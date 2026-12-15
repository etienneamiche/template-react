import { createMemoryHistory } from '@tanstack/react-router';
import { render, screen, waitFor, within } from '@testing-library/react';
import { userEvent } from '@testing-library/user-event';
import { HttpResponse, http, type JsonBodyType } from 'msw';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { server, testUser } from '@/test/server';
import { App } from '../App';
import { makeRouter } from '../router';
import { reloadPage } from './reloadPage';

vi.mock('./reloadPage', () => ({ reloadPage: vi.fn() }));
beforeEach(() => vi.mocked(reloadPage).mockClear());

const alice = { id: 'alice', name: 'Alice Martin', email: 'alice@example.test' };
const bob = { id: 'bob', name: 'Bob Durand', email: null };

function renderAt(path: string) {
  const router = makeRouter(createMemoryHistory({ initialEntries: [path] }));
  render(<App config={{ environment: 'local' }} router={router} />);
}

/** /api/me answers with this status and body. */
function answerMe(status: number, body: JsonBodyType = {}) {
  server.use(http.get('/api/me', () => HttpResponse.json(body, { status })));
}

async function openPicker() {
  const user = userEvent.setup();
  await user.click(await screen.findByRole('button', { name: 'Compte de Dev Local' }));
  await user.click(await screen.findByRole('menuitem', { name: 'Naviguer en tant que…' }));
  return user;
}

describe('current user', () => {
  it('shows the app to a signed-in user, with their name', async () => {
    renderAt('/');
    expect(await screen.findByRole('button', { name: 'Compte de Dev Local' })).toBeVisible();
    expect(screen.getByRole('link', { name: 'Contact' })).toBeVisible();
    expect(screen.queryByRole('region', { name: 'Impersonation en cours' })).toBeNull();
  });

  it('hides what the user may not do, and says so to a user who follows a link', async () => {
    answerMe(200, { ...testUser, permissions: [] });
    renderAt('/contact');
    expect(await screen.findByText('Accès refusé')).toBeVisible();
    expect(screen.queryByRole('button', { name: 'Envoyer' })).toBeNull();
    expect(screen.queryByRole('link', { name: 'Contact' })).toBeNull();
  });

  it('offers to sign in when the user is not signed in', async () => {
    answerMe(401);
    renderAt('/');
    await userEvent.setup().click(await screen.findByRole('button', { name: 'Se connecter' }));
    expect(reloadPage).toHaveBeenCalledOnce();
  });

  it('tries again when the API failed', async () => {
    answerMe(500);
    renderAt('/');
    const retry = await screen.findByRole('button', { name: 'Réessayer' });
    answerMe(200, testUser);
    await userEvent.setup().click(retry);
    expect(await screen.findByRole('heading', { name: 'Bienvenue' })).toBeVisible();
  });

  it('keeps what the user was typing when the session expires, and offers to sign in', async () => {
    server.use(http.post('/api/contact/messages', () => HttpResponse.json({}, { status: 401 })));
    renderAt('/contact?subject=bug');
    const user = userEvent.setup();
    const message = await screen.findByRole('textbox', { name: 'Message' });
    await user.type(screen.getByRole('textbox', { name: 'Nom' }), 'Ada');
    await user.type(screen.getByRole('textbox', { name: 'E-mail' }), 'ada@example.com');
    await user.type(message, 'La page des factures est vide.');
    await user.click(screen.getByRole('checkbox', { name: "J'accepte d'être recontacté" }));
    await user.click(screen.getByRole('button', { name: 'Envoyer' }));

    await user.click(await screen.findByRole('button', { name: 'Se reconnecter' }));
    expect(reloadPage).toHaveBeenCalledOnce();
    expect(message).toHaveValue('La page des factures est vide.');
  });
});

describe('impersonation', () => {
  it('is not offered without the permission', async () => {
    answerMe(200, { ...testUser, permissions: ['Contact.Send'] });
    renderAt('/');
    await userEvent
      .setup()
      .click(await screen.findByRole('button', { name: 'Compte de Dev Local' }));
    expect(await screen.findByText('dev@example.test')).toBeVisible();
    expect(screen.queryByRole('menuitem', { name: 'Naviguer en tant que…' })).toBeNull();
  });

  it('searches the directory, without the current user, then acts as the chosen one', async () => {
    const searches: (string | null)[] = [];
    server.use(
      http.get('/api/users', ({ request }) => {
        const search = new URL(request.url).searchParams.get('search');
        searches.push(search);
        return HttpResponse.json(search === 'bob' ? [bob] : [alice, bob, testUser]);
      }),
    );
    renderAt('/');
    const user = await openPicker();
    const list = await screen.findByRole('list', { name: 'Utilisateurs trouvés' });
    expect(within(list).getAllByRole('button')).toHaveLength(2);

    await user.type(screen.getByRole('searchbox', { name: 'Rechercher un utilisateur' }), 'bob');
    await waitFor(() => expect(screen.queryByRole('button', { name: /Alice/ })).toBeNull());
    expect(searches).toEqual(['', 'bob']);

    await user.click(screen.getByRole('button', { name: /Bob Durand/ }));
    expect(sessionStorage.getItem('impersonated-user')).toBe('bob');
    expect(reloadPage).toHaveBeenCalledOnce();
  });

  it('says when the environment has no directory', async () => {
    server.use(http.get('/api/users', () => HttpResponse.json({}, { status: 501 })));
    renderAt('/');
    await openPicker();
    expect(
      await screen.findByText(
        "L'annuaire des utilisateurs n'est pas disponible dans cet environnement.",
      ),
    ).toBeVisible();
  });

  it('shows on every page who the user acts as, with the way back', async () => {
    sessionStorage.setItem('impersonated-user', 'alice');
    answerMe(200, {
      ...alice,
      roles: ['membre'],
      permissions: ['Contact.Send'],
      impersonatedBy: { id: 'dev', name: 'Dev Local', email: null },
    });
    renderAt('/contact');
    const banner = await screen.findByRole('region', { name: 'Impersonation en cours' });
    expect(banner).toHaveTextContent(
      'Vous naviguez en tant que Alice Martin (connecté : Dev Local)',
    );

    await userEvent
      .setup()
      .click(within(banner).getByRole('button', { name: 'Revenir à mon compte' }));
    expect(sessionStorage.getItem('impersonated-user')).toBeNull();
    expect(reloadPage).toHaveBeenCalledOnce();
  });

  it('gives the way back when the API refuses the impersonated user', async () => {
    sessionStorage.setItem('impersonated-user', 'gone');
    answerMe(400);
    renderAt('/');
    await userEvent
      .setup()
      .click(await screen.findByRole('button', { name: 'Revenir à mon compte' }));
    expect(sessionStorage.getItem('impersonated-user')).toBeNull();
    expect(reloadPage).toHaveBeenCalledOnce();
  });
});
