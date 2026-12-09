// Native Deno HTTP harness: imports the real handler, no network/provider mocks.
const serve = Deno.serve;
Deno.serve = ((handler: Deno.ServeHandler) => serve({hostname:'127.0.0.1',port:Number(Deno.env.get('TURNIA_TEST_PORT'))},handler)) as typeof Deno.serve;
await import(Deno.args[0]);
