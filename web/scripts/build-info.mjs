// Release, build id and build time shown in the site footer. Evaluated once per site build
// (astro.config.mjs passes the values to the pages as PUBLIC_* env), so every page agrees.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

// The site build and its tests both run from web/, one folder below the game project.
const PROJECT_FILE = resolve(process.cwd(), '../project.godot');

/** Reads `config/version="x.y.z"` from the text of a Godot project file. */
export function parseReleaseVersion(projectText) {
  return /^config\/version="([^"]+)"/m.exec(projectText)?.[1];
}

function readRelease() {
  try {
    return parseReleaseVersion(readFileSync(PROJECT_FILE, 'utf8')) ?? 'unknown';
  } catch {
    return 'unknown';
  }
}

/** The exported game's build id when CI passes one, else the commit's short SHA. */
function readBuild(gameBuild) {
  if (gameBuild) return gameBuild;
  try {
    const sha = execFileSync('git', ['rev-parse', '--short', 'HEAD'], {
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
    }).trim();
    return sha || 'dev';
  } catch {
    return 'dev';
  }
}

export function readBuildInfo(env = process.env) {
  return {
    release: readRelease(),
    build: readBuild(env.PUBLIC_GAME_BUILD),
    builtAt: new Date().toISOString(),
  };
}
