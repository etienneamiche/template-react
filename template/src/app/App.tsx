import { TooltipProvider } from '@marblestudio/ui';
import { RouterProvider } from '@tanstack/react-router';
import { useState } from 'react';
import type { AppConfig } from '@/config';
import { ConfigProvider } from './ConfigProvider';
import { makeRouter } from './router';

/** The providers, then the router. */
export function App({
  config,
  router: given,
}: {
  config: AppConfig;
  router?: ReturnType<typeof makeRouter>;
}) {
  const [router] = useState(() => given ?? makeRouter());
  return (
    <ConfigProvider config={config}>
      <TooltipProvider>
        <RouterProvider router={router} />
      </TooltipProvider>
    </ConfigProvider>
  );
}
