import * as NodeOS from "node:os";
import * as Effect from "effect/Effect";
import * as Path from "effect/Path";
import { assert, it } from "vite-plus/test";

import { hydratePosixHome, resolveBaseDir } from "./os-jank.ts";

it("hydrates HOME for minimal service environments from the user account", () => {
  const env: NodeJS.ProcessEnv = {};

  hydratePosixHome(env);

  assert.equal(env.HOME, NodeOS.userInfo().homedir);
});

it("hydrates HOME independently of a blank process HOME", () => {
  const originalHome = process.env.HOME;
  const env: NodeJS.ProcessEnv = { HOME: " " };

  try {
    process.env.HOME = " ";
    hydratePosixHome(env);
  } finally {
    if (originalHome === undefined) {
      delete process.env.HOME;
    } else {
      process.env.HOME = originalHome;
    }
  }

  assert.equal(env.HOME, NodeOS.userInfo().homedir);
});

it("preserves an explicitly configured HOME", () => {
  const env: NodeJS.ProcessEnv = { HOME: "/custom/home" };

  hydratePosixHome(env, () => {
    throw new Error("HOME lookup should not run");
  });

  assert.equal(env.HOME, "/custom/home");
});

// The desktop's WSL backend omits t3Home on purpose, so this default is the
// only thing keeping the personal build's Linux-side state out of the
// official app's ~/.t3.
it("defaults the server base dir to the personal home", () => {
  const baseDir = Effect.runSync(resolveBaseDir(undefined).pipe(Effect.provide(Path.layer)));

  assert.equal(baseDir, `${NodeOS.homedir()}/.t3-personal`);
});

it("keeps an explicitly configured base dir untouched by the personal default", () => {
  const baseDir = Effect.runSync(resolveBaseDir("/tmp/t3-home").pipe(Effect.provide(Path.layer)));

  assert.equal(baseDir, "/tmp/t3-home");
});
