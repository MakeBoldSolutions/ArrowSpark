interface ImportMetaEnv {
  /** Base URL of the reactions API, e.g. https://makeboldspark.com. Unset means "unreachable". */
  readonly PUBLIC_REACTIONS_URL?: string;
  /** Build id of the exported game; the Play page frames /game/<id>/index.html. */
  readonly PUBLIC_GAME_BUILD?: string;
  /** Release version from the game project; set at build time by astro.config.mjs. */
  readonly PUBLIC_RELEASE: string;
  /** Build id: the exported game's id, else the commit's short SHA. */
  readonly PUBLIC_BUILD_ID: string;
  /** ISO 8601 UTC time the site build started. */
  readonly PUBLIC_BUILT_AT: string;
  /** "true" after the showcase closes: reaction forms are replaced and local queues cleared. */
  readonly PUBLIC_FEEDBACK_CLOSED?: string;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}
