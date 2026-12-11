import { setupServer } from 'msw/node';

/** The API of the tests, simulated by MSW. Each test gives its answers with server.use(); a request
    no test answers fails (vitest.setup.ts). */
export const server = setupServer();
