import { reloadPage } from './reloadPage';

/** The permission of the API (MarbleStudio.Hosting) to act as another user. */
export const impersonatePermission = 'Users.Impersonate';

const key = 'impersonated-user';

/** The user this tab acts as, sent by apiFetch with each call; null when acting as oneself. Kept in
    the session of the tab: a reload keeps it, another tab is not concerned. */
export function getImpersonatedId(): string | null {
  return sessionStorage.getItem(key);
}

/** Acts as another user. The page reloads: nothing shown or cached for the previous user remains. */
export function startImpersonating(id: string): void {
  sessionStorage.setItem(key, id);
  reloadPage();
}

/** Acts as oneself again. */
export function stopImpersonating(): void {
  sessionStorage.removeItem(key);
  reloadPage();
}
